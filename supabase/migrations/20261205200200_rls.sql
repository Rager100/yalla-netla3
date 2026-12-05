-- =====================================================================
-- Row Level Security
-- =====================================================================
alter table public.profiles enable row level security;
alter table public.places enable row level security;
alter table public.place_members enable row level security;
alter table public.reviews enable row level security;
alter table public.points_ledger enable row level security;
alter table public.favorites enable row level security;
alter table public.saved_lists enable row level security;
alter table public.saved_list_places enable row level security;
alter table public.trips enable row level security;
alter table public.trip_stops enable row level security;
alter table public.bookings enable row level security;

-- profiles: public names (shown next to reviews); only the name and settings are editable.
create policy "profiles are readable" on public.profiles
  for select to anon, authenticated using (true);
create policy "users update own profile" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
revoke update on public.profiles from anon, authenticated;
grant update (display_name, avatar_url, notifications) on public.profiles to authenticated;

-- places: everyone reads active places; staff edit their own venue's details.
create policy "active places are readable" on public.places
  for select to anon, authenticated
  using (is_active or public.is_place_member(id));
create policy "staff update their place" on public.places
  for update to authenticated
  using (public.is_place_member(id)) with check (public.is_place_member(id));
revoke update on public.places from anon, authenticated;
grant update (name, area, type_label, price_level, open_until, cover_url, photo_count, tags, moods, phone, whatsapp, lat, lng)
  on public.places to authenticated;

create policy "members see own memberships" on public.place_members
  for select to authenticated using (user_id = (select auth.uid()));

-- reviews: public read, author writes.
create policy "reviews are readable" on public.reviews
  for select to anon, authenticated using (true);
create policy "users write own review" on public.reviews
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "users edit own review" on public.reviews
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "users delete own review" on public.reviews
  for delete to authenticated using (user_id = (select auth.uid()));
revoke update on public.reviews from anon, authenticated;
grant update (rating, body) on public.reviews to authenticated;

-- points ledger: read-only for the owner; written only by triggers.
create policy "users read own points" on public.points_ledger
  for select to authenticated using (user_id = (select auth.uid()));

-- favorites
create policy "users manage own favorites" on public.favorites
  for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- saved lists
create policy "users manage own lists" on public.saved_lists
  for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "users manage own list places" on public.saved_list_places
  for all to authenticated
  using (exists (select 1 from public.saved_lists l where l.id = list_id and l.user_id = (select auth.uid())))
  with check (exists (select 1 from public.saved_lists l where l.id = list_id and l.user_id = (select auth.uid())));

-- trips
create policy "users manage own trips" on public.trips
  for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "users manage own trip stops" on public.trip_stops
  for all to authenticated
  using (exists (select 1 from public.trips t where t.id = trip_id and t.user_id = (select auth.uid())))
  with check (exists (select 1 from public.trips t where t.id = trip_id and t.user_id = (select auth.uid())));

-- bookings: guest sees/creates/cancels own; venue staff see and confirm theirs.
create policy "guests and staff read bookings" on public.bookings
  for select to authenticated
  using (user_id = (select auth.uid()) or public.is_place_member(place_id));
create policy "guests create bookings" on public.bookings
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "guests and staff update bookings" on public.bookings
  for update to authenticated
  using (user_id = (select auth.uid()) or public.is_place_member(place_id));
revoke update on public.bookings from anon, authenticated;
grant update (status) on public.bookings to authenticated;

-- =====================================================================
-- Storage: review photos & videos, stored under <user_id>/...
-- =====================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'review-media', 'review-media', true, 52428800,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'video/mp4', 'video/quicktime']
)
on conflict (id) do nothing;

create policy "users upload own review media" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'review-media' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "users delete own review media" on storage.objects
  for delete to authenticated
  using (bucket_id = 'review-media' and (storage.foldername(name))[1] = (select auth.uid())::text);
