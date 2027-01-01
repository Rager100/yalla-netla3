-- The app's owner (profiles.is_admin) can edit every venue from inside the app:
-- menu, offers, events, replies and bookings, also for a venue that is hidden.
-- All the policies and functions of the venue dashboard ask these two functions.
create or replace function private.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and is_admin)
$$;
revoke all on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to authenticated;

create or replace function private.is_place_member(p_place_id text)
returns boolean language sql stable security definer set search_path = '' as $$
 select exists(select 1 from public.place_members m join public.places p on p.id=m.place_id
   where m.place_id=p_place_id and m.user_id=auth.uid() and p.is_active)
   or private.is_admin()
$$;

create or replace function private.owns_venue(venue text)
returns boolean language sql stable security definer set search_path = '' as $$
 select exists(select 1 from public.place_members m join public.places p on p.id=m.place_id
   where m.place_id=venue and m.user_id=auth.uid() and m.role='owner' and p.is_active)
   or private.is_admin()
$$;

-- An admin can remove a review, never rewrite it: the words stay the guest's own.
create or replace function public.admin_delete_review(p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  update public.content_reports set status = 'actioned', handled_at = now()
   where review_id = p_id and status = 'open';
  delete from public.reviews where id = p_id;
  if not found then
    raise exception 'التقييم مو موجود' using errcode = '22023';
  end if;
end $$;
revoke all on function public.admin_delete_review(uuid) from public, anon;
grant execute on function public.admin_delete_review(uuid) to authenticated;
