-- One private profile per Auth identity. Keep existing names, balances, roles and codes.
-- No email or password is copied into public tables.
create or replace function private.ensure_profile(p_id uuid, metadata jsonb, joined timestamptz)
returns void language plpgsql security definer set search_path = '' as $$
declare
  label text;
begin
  label := coalesce(
    nullif(btrim(regexp_replace(metadata ->> 'display_name', '[[:space:]]+', ' ', 'g')), ''),
    nullif(btrim(regexp_replace(metadata ->> 'full_name', '[[:space:]]+', ' ', 'g')), ''),
    'ضيف');
  for attempt in 1..8 loop
    begin
      insert into public.profiles (id, display_name, friend_code, created_at)
      values (p_id, left(label,40), private.new_friend_code(), coalesce(joined, now()))
      on conflict (id) do nothing;
      return;
    exception when unique_violation then
      -- Two signups can choose the same free code before either has committed.
      if attempt = 8 then raise; end if;
    end;
  end loop;
end;
$$;
revoke execute on function private.ensure_profile(uuid,jsonb,timestamptz), private.new_friend_code()
  from public, anon, authenticated;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform private.ensure_profile(new.id, new.raw_user_meta_data, new.created_at);
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

do $$
declare
  u record;
begin
  for u in select a.id, a.raw_user_meta_data, a.created_at
           from auth.users a left join public.profiles p on p.id=a.id where p.id is null
  loop
    perform private.ensure_profile(u.id, u.raw_user_meta_data, u.created_at);
  end loop;
end;
$$;
update public.profiles set friend_code=private.new_friend_code() where friend_code is null;
alter table public.profiles alter column friend_code set not null;
update public.profiles set display_name='ضيف' where display_name !~ '[^[:space:]]';
alter table public.profiles add constraint profiles_nonblank_name check (display_name ~ '[^[:space:]]');

-- Never derive an eligibility decision from a caller-supplied booking user ID.
-- PostgreSQL runs BEFORE triggers of the same type in alphabetical order.
alter trigger bookings_set_owner on public.bookings rename to bookings_assign_owner;

drop policy "profiles are readable" on public.profiles;
create policy "read own profile" on public.profiles for select to authenticated
  using (id = (select auth.uid()));
revoke all on public.profiles, public.place_members, public.points_ledger from public, anon, authenticated;
grant select on public.profiles, public.place_members, public.points_ledger to authenticated;
grant update(display_name, avatar_url, notifications) on public.profiles to authenticated;
revoke truncate, references, trigger on public.follows, public.favorites, public.bookings,
  public.saved_lists, public.saved_list_places, public.trips, public.trip_stops,
  public.reviews, public.redemptions from public, anon, authenticated;

-- Limited projections for contacts and staff. Definer functions are outside the API schema.
create function private.friend_by_code(p_code text)
returns table(id uuid, display_name text, points integer)
language sql stable security definer set search_path = '' as $$
  select p.id,p.display_name,p.points from public.profiles p
  where (select auth.uid()) is not null and p.friend_code = upper(btrim(p_code))
    and char_length(btrim(p_code))=6;
$$;
create function public.friend_by_code(p_code text)
returns table(id uuid, display_name text, points integer)
language sql stable security invoker set search_path = '' as $$
  select * from private.friend_by_code(p_code);
$$;

create function private.followed_profiles()
returns table(id uuid, display_name text, points integer)
language sql stable security definer set search_path = '' as $$
  select p.id,p.display_name,p.points from public.follows f
  join public.profiles p on p.id=f.followee_id
  where f.follower_id=(select auth.uid()) order by p.points desc,p.id;
$$;
create function public.followed_profiles()
returns table(id uuid, display_name text, points integer)
language sql stable security invoker set search_path = '' as $$
  select * from private.followed_profiles();
$$;

create function private.booking_guest_names(p_place text)
returns table(id uuid, display_name text)
language sql stable security definer set search_path = '' as $$
  select distinct p.id,p.display_name from public.bookings b join public.profiles p on p.id=b.user_id
  where b.place_id=p_place and private.is_place_member(p_place)
    and b.booking_date >= (now() at time zone 'Asia/Baghdad')::date;
$$;
create function public.booking_guest_names(p_place text)
returns table(id uuid, display_name text)
language sql stable security invoker set search_path = '' as $$
  select * from private.booking_guest_names(p_place);
$$;

revoke execute on function private.friend_by_code(text), private.followed_profiles(),
  private.booking_guest_names(text), public.friend_by_code(text), public.followed_profiles(),
  public.booking_guest_names(text) from public, anon;
grant execute on function private.friend_by_code(text), private.followed_profiles(),
  private.booking_guest_names(text), public.friend_by_code(text), public.followed_profiles(),
  public.booking_guest_names(text) to authenticated;
