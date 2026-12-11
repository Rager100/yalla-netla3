-- Admins: an account that can make other accounts owners (or staff) of a place
-- from inside the app, instead of running SQL. Clients cannot change is_admin:
-- profiles only grants UPDATE on display_name, avatar_url and notifications.
-- The first admin is set by hand in the SQL editor:
--   update public.profiles set is_admin = true
--   where id = (select id from auth.users where email = '<admin email>');

alter table public.profiles add column if not exists is_admin boolean not null default false;

create or replace function private.require_admin() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and is_admin) then
    raise exception 'admins only' using errcode = '42501';
  end if;
end; $$;

-- Find an account by its sign-in email (exact match, case-insensitive).
create or replace function public.admin_find_user(p_email text)
returns table (id uuid, display_name text, email text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_admin();
  return query
    select u.id, coalesce(p.display_name, 'ضيف'), u.email::text
    from auth.users u left join public.profiles p on p.id = u.id
    where lower(u.email) = lower(trim(p_email))
    limit 1;
end; $$;

-- Every owner and staff member of every place, newest first.
create or replace function public.admin_members()
returns table (place_id text, place_name text, user_id uuid, display_name text, email text, role public.member_role, created_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_admin();
  return query
    select m.place_id, pl.name, m.user_id, coalesce(p.display_name, 'ضيف'), u.email::text, m.role, m.created_at
    from public.place_members m
    join public.places pl on pl.id = m.place_id
    join auth.users u on u.id = m.user_id
    left join public.profiles p on p.id = m.user_id
    order by m.created_at desc;
end; $$;

-- Make an account the owner (or staff) of a place; changes the role if already a member.
create or replace function public.admin_set_member(p_user uuid, p_place text, p_role public.member_role default 'owner')
returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  insert into public.place_members (place_id, user_id, role)
  values (p_place, p_user, p_role)
  on conflict (place_id, user_id) do update set role = excluded.role;
end; $$;

create or replace function public.admin_remove_member(p_user uuid, p_place text)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  delete from public.place_members where place_id = p_place and user_id = p_user;
end; $$;

revoke execute on function private.require_admin() from public, anon, authenticated;
revoke execute on function public.admin_find_user(text) from public, anon;
revoke execute on function public.admin_members() from public, anon;
revoke execute on function public.admin_set_member(uuid, text, public.member_role) from public, anon;
revoke execute on function public.admin_remove_member(uuid, text) from public, anon;
grant execute on function public.admin_find_user(text) to authenticated;
grant execute on function public.admin_members() to authenticated;
grant execute on function public.admin_set_member(uuid, text, public.member_role) to authenticated;
grant execute on function public.admin_remove_member(uuid, text) to authenticated;
