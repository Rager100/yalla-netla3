-- Retain history and the linked owners' workspace, without listing samples.
alter table public.places add column is_demo boolean not null default false;
update public.places set is_demo=true, featured=false,
  is_active=(id='rooftop-zayouna' and is_active)
where id in ('grill-karrada','tigris-cafe','sham-restaurant','escape-mansour','study-cafe-arasat','rooftop-zayouna')
  and phone ~ '^[+]964770000000[1-6]$';
update public.offers set active=false where place_id in
  (select id from public.places where is_demo);

create or replace function private.is_place_member(p_place_id text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.place_members where place_id=p_place_id and user_id=auth.uid())
 or (exists(select from public.profiles where id=auth.uid() and is_admin)
     and exists(select from public.places where id=p_place_id and is_active and not is_demo))
$$;
alter policy "active places are readable" on public.places
  using ((is_active and not is_demo) or private.is_place_member(id));
alter policy "offers are readable" on public.offers
  using (exists(select 1 from public.places p where p.id=place_id and p.is_active));
alter policy "events are readable" on public.events
  using (exists(select 1 from public.places p where p.id=place_id and p.is_active));
alter policy "menus are readable" on public.menu_items
  using (exists(select 1 from public.places p where p.id=place_id and p.is_active));

-- Do not accept new bookings against archived/sample ids from stale clients.
create policy book_live_venue on public.bookings as restrictive for insert to authenticated
  with check (exists(select 1 from public.places p where p.id=place_id and p.is_active and not p.is_demo));

create function public.admin_add_place(p_name text, p_area text, p_category public.place_category,
 p_lat double precision,p_lng double precision,p_price integer,p_phone text)
returns text language plpgsql security definer set search_path='' as $$
declare
  new_id text:=gen_random_uuid()::text;
  label text:=btrim(p_name);
  district text:=btrim(p_area);
  tel text:=nullif(btrim(p_phone),'');
begin
  perform private.require_admin();
  if coalesce(length(label),0) not between 1 and 100 or
     coalesce(length(district),0) not between 1 and 80 or
     p_category is null or p_price is null or p_price not between 1 and 3 or
     p_lat is null or p_lat not between -85 and 85 or p_lng is null or p_lng not between -180 and 180 or
     (tel is not null and tel !~ '^[+]?[0-9 ()-]{7,22}$') then
    raise exception 'invalid venue' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(lower(label),0));
  if exists(select 1 from public.places where is_active and not is_demo and lower(btrim(name))=lower(label)
    and abs(lat-p_lat)<0.0002 and abs(lng-p_lng)<0.0002) then
    raise exception 'duplicate venue' using errcode='23505';
  end if;
  insert into public.places(id,name,area,category,type_label,lat,lng,price_level,phone)
    values(new_id,label,district,p_category,case p_category when 'restaurant' then 'مطعم'
      when 'cafe' then 'كافيه' else 'ترفيه' end,p_lat,p_lng,p_price,tel);
  return new_id;
end $$;
revoke all on function public.admin_add_place(text,text,public.place_category,double precision,double precision,integer,text) from public,anon;
grant execute on function public.admin_add_place(text,text,public.place_category,double precision,double precision,integer,text) to authenticated;
create or replace function public.management_summary() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform private.require_admin();
 return jsonb_build_object(
 'users',(select count(*) from public.profiles),
 'new_users',(select count(*) from public.profiles where created_at>=now()-interval '7 days'),
 'places',(select count(*) from public.places where is_active and not is_demo),
 'unassigned',(select count(*) from public.places p where is_active and not is_demo and not exists(select from public.place_members m where m.place_id=p.id and m.role='owner')),
 'pending',(select count(*) from public.bookings where place_id in (select id from public.places where not is_demo) and status='pending'),
 'today',(select count(*) from public.bookings where place_id in (select id from public.places where not is_demo) and booking_date=(now() at time zone 'Asia/Baghdad')::date and status<>'cancelled'),
 'redeemed',(select count(*) from public.redemptions where place_id in (select id from public.places where not is_demo) and redeemed_at>=now()-interval '7 days'),
 'reports',(select count(*) from public.content_reports where status='open'),
 'urgent',(select count(*) from public.content_reports where status='open' and created_at<=now()-interval '20 hours'),
 'by_place',(select coalesce(jsonb_object_agg(place_id,n),'{}'::jsonb) from
 (select place_id,count(*) n from public.bookings where place_id in (select id from public.places where not is_demo) and status='pending' group by place_id) as counts));
end $$;
