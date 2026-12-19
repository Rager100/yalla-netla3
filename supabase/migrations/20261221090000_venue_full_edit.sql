-- Venue owners and Outly admins edit every listing field (name, area, category,
-- type, price, hours, tags, moods, location, photos, contacts, services).
-- Admins can also feature, hide or show a venue.
alter policy "staff update their place" on public.places
  using (private.owns_venue(id) or exists(select 1 from public.profiles where id=(select auth.uid()) and is_admin))
  with check (private.owns_venue(id) or exists(select 1 from public.profiles where id=(select auth.uid()) and is_admin));

grant update (category) on public.places to authenticated;

create or replace function public.admin_set_place_flags(p_place text, p_featured boolean default null, p_active boolean default null)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform private.require_admin();
  update public.places
     set featured = coalesce(p_featured, featured),
         is_active = coalesce(p_active, is_active)
   where id = p_place;
  if not found then raise exception 'المكان مو موجود'; end if;
end $$;
revoke all on function public.admin_set_place_flags(text, boolean, boolean) from public, anon;
grant execute on function public.admin_set_place_flags(text, boolean, boolean) to authenticated;
notify pgrst, 'reload schema';
