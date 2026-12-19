-- Only an explicit assignment grants access to guest data, QR and bookings.
create or replace function private.is_place_member(p_place_id text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.place_members m join public.places p on p.id=m.place_id
   where m.place_id=p_place_id and m.user_id=auth.uid() and p.is_active)
$$;
create function private.owns_venue(venue text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.place_members m join public.places p on p.id=m.place_id
   where m.place_id=venue and m.user_id=auth.uid() and m.role='owner' and p.is_active)
$$;
revoke all on function private.owns_venue(text) from public,anon;
grant execute on function private.owns_venue(text) to authenticated;

-- Business insights belong to the assigned owner.
create or replace function public.place_stats(p_place_id text, p_days integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  since timestamptz := now() - make_interval(days => p_days);
  prev timestamptz := now() - make_interval(days => 2 * p_days);
begin
  if not private.owns_venue(p_place_id) then
    raise exception 'ما عندك صلاحية على هذا المكان';
  end if;
  return jsonb_build_object(
    'views', (select count(*) from public.place_events where place_id = p_place_id and kind = 'view' and created_at >= since),
    'views_prev', (select count(*) from public.place_events where place_id = p_place_id and kind = 'view' and created_at >= prev and created_at < since),
    'calls', (select count(*) from public.place_events where place_id = p_place_id and kind = 'call' and created_at >= since),
    'calls_prev', (select count(*) from public.place_events where place_id = p_place_id and kind = 'call' and created_at >= prev and created_at < since),
    'whatsapp', (select count(*) from public.place_events where place_id = p_place_id and kind = 'whatsapp' and created_at >= since),
    'whatsapp_prev', (select count(*) from public.place_events where place_id = p_place_id and kind = 'whatsapp' and created_at >= prev and created_at < since),
    'directions', (select count(*) from public.place_events where place_id = p_place_id and kind in ('directions','taxi') and created_at >= since),
    'bookings', (select count(*) from public.bookings where place_id = p_place_id and created_at >= since and status <> 'cancelled'),
    'redemptions', (select count(*) from public.redemptions where place_id = p_place_id and redeemed_at >= since),
    'reviews', (select count(*) from public.reviews where place_id = p_place_id and created_at >= since),
    'by_weekday', (select coalesce(jsonb_object_agg(d, n), '{}'::jsonb) from (
        select extract(isodow from booking_date)::integer as d, count(*) as n
          from public.bookings
         where place_id = p_place_id and status <> 'cancelled' and booking_date >= (since)::date
         group by 1) x)
  );
end;
$$;

-- Directory editors can maintain listing information but cannot act as venue staff.
alter policy "staff update their place" on public.places
  using (private.owns_venue(id) or (is_active and not is_demo and
    exists(select 1 from public.profiles where id=(select auth.uid()) and is_admin)))
  with check (private.owns_venue(id) or (is_active and not is_demo and
    exists(select 1 from public.profiles where id=(select auth.uid()) and is_admin)));

do $$
declare t text;
begin
 foreach t in array array['menu_items','events','offers','review_replies'] loop
   execute format('create policy owner_insert on public.%I as restrictive for insert to authenticated with check (private.owns_venue(place_id))',t);
   execute format('create policy owner_update on public.%I as restrictive for update to authenticated using (private.owns_venue(place_id)) with check (private.owns_venue(place_id))',t);
   execute format('create policy owner_delete on public.%I as restrictive for delete to authenticated using (private.owns_venue(place_id))',t);
 end loop;
end $$;

-- A PostgREST computed field exposes one boolean, never the membership list.
create function public.accepts_bookings(venue public.places) returns boolean
language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.places p
    join public.place_members m on m.place_id=p.id
    join auth.users u on m.user_id=u.id
    where p.id=venue.id and p.is_active and not p.is_demo
      and u.email_confirmed_at is not null and (u.banned_until is null or u.banned_until<now()))
$$;
revoke all on function public.accepts_bookings(public.places) from public;
grant execute on function public.accepts_bookings(public.places) to anon, authenticated;
alter policy book_live_venue on public.bookings with check (
  exists(select 1 from public.places p where p.id=place_id and public.accepts_bookings(p)));

-- Fall back to an actionable message even on clients that predate the flag.
create or replace function public.bookings_guard() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then
   if not exists(select 1 from public.places p where p.id=new.place_id and public.accepts_bookings(p)) then
     raise exception 'الحجز عبر التطبيق غير متاح لهذا المكان حالياً';
   end if;
   new.status:='pending';
   if new.booking_date < (now() at time zone 'Asia/Baghdad')::date then
     raise exception 'لا يمكن الحجز بتاريخ سابق';
   end if;
   if coalesce((select points from public.profiles where id=coalesce(new.user_id,auth.uid())),0)<250 then
     raise exception 'الحجز لأعضاء «مستكشف» وفوق: تحتاج 250 نقطة';
   end if;
 elsif tg_op='UPDATE' then
   if not private.is_place_member(old.place_id) then
     if new.status <> 'cancelled' then raise exception 'تگدر بس تلغي الحجز'; end if;
     new:=old;
     new.status:='cancelled';
   else
     if old.status='cancelled' and new.status<>'cancelled' then raise exception 'الحجز ملغي'; end if;
     if new.status='pending' and old.status<>'pending' then raise exception 'ما تگدر ترجع الحجز إلى الانتظار'; end if;
     new.user_id:=old.user_id;
     new.place_id:=old.place_id;
   end if;
 end if;
 return new;
end $$;
create or replace function public.management_summary() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform private.require_admin();
 return jsonb_build_object(
 'users',(select count(*) from public.profiles),
 'new_users',(select count(*) from public.profiles where created_at>=now()-interval '7 days'),
 'places',(select count(*) from public.places where is_active and not is_demo),
 'unassigned',(select count(*) from public.places p where is_active and not is_demo and not exists(select from public.place_members m where m.place_id=p.id and m.role='owner')),
 'pending',(select count(*) from public.bookings where place_id in (select id from public.places where not is_demo) and status='pending' and booking_date>=(now() at time zone 'Asia/Baghdad')::date),
 'today',(select count(*) from public.bookings where place_id in (select id from public.places where not is_demo) and booking_date=(now() at time zone 'Asia/Baghdad')::date and status<>'cancelled'),
 'redeemed',(select count(*) from public.redemptions where place_id in (select id from public.places where not is_demo) and redeemed_at>=now()-interval '7 days'),
 'reports',(select count(*) from public.content_reports where status='open'),
 'urgent',(select count(*) from public.content_reports where status='open' and created_at<=now()-interval '20 hours'),
 'by_place',(select coalesce(jsonb_object_agg(place_id,n),'{}'::jsonb) from
 (select place_id,count(*) n from public.bookings where place_id in (select id from public.places where not is_demo) and status='pending' and booking_date>=(now() at time zone 'Asia/Baghdad')::date group by place_id) as counts));
end $$;
notify pgrst, 'reload schema';
