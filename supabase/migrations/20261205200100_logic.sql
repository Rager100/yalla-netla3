-- =====================================================================
-- Triggers, helper functions and RPCs
-- =====================================================================

-- Create a profile whenever someone signs up.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''), 'ضيف')
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Is the current user staff of this place?
create function public.is_place_member(p_place_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.place_members
    where place_id = p_place_id and user_id = (select auth.uid())
  );
$$;

-- Reviews: fill author, award points (20 + 10 photo + 30 video), update place rating.
create function public.reviews_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.user_id := auth.uid();
  select display_name into new.author_name from public.profiles where id = new.user_id;
  new.author_name := coalesce(new.author_name, 'ضيف');
  return new;
end;
$$;

create function public.reviews_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  earned integer := 20
    + case when new.photo_path is not null then 10 else 0 end
    + case when new.video_path is not null then 30 else 0 end;
begin
  update public.places
     set rating_total = rating_total + new.rating,
         review_count = review_count + 1
   where id = new.place_id;

  insert into public.points_ledger (user_id, amount, reason, review_id)
  values (new.user_id, earned, 'review', new.id);

  update public.profiles set points = points + earned where id = new.user_id;
  return new;
end;
$$;

create function public.reviews_after_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.rating <> old.rating then
    update public.places
       set rating_total = rating_total - old.rating + new.rating
     where id = new.place_id;
  end if;
  return new;
end;
$$;

create function public.reviews_after_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.places
     set rating_total = greatest(rating_total - old.rating, 0),
         review_count = greatest(review_count - 1, 0)
   where id = old.place_id;
  return old;
end;
$$;

create trigger reviews_before_insert before insert on public.reviews
  for each row execute function public.reviews_before_insert();
create trigger reviews_after_insert after insert on public.reviews
  for each row execute function public.reviews_after_insert();
create trigger reviews_after_update after update of rating on public.reviews
  for each row execute function public.reviews_after_update();
create trigger reviews_after_delete after delete on public.reviews
  for each row execute function public.reviews_after_delete();

-- Owner-side fields are forced on insert so clients cannot spoof them.
create function public.set_owner()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.user_id := auth.uid();
  return new;
end;
$$;

create trigger bookings_set_owner before insert on public.bookings
  for each row execute function public.set_owner();
create trigger trips_set_owner before insert on public.trips
  for each row execute function public.set_owner();
create trigger saved_lists_set_owner before insert on public.saved_lists
  for each row execute function public.set_owner();
create trigger favorites_set_owner before insert on public.favorites
  for each row execute function public.set_owner();

-- New bookings always start as pending; a guest may only cancel.
create function public.bookings_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.status := 'pending';
    if new.booking_date < current_date then
      raise exception 'لا يمكن الحجز بتاريخ سابق';
    end if;
  elsif tg_op = 'UPDATE' then
    if not public.is_place_member(old.place_id) then
      -- the guest: may only cancel, nothing else changes
      if new.status <> 'cancelled' then
        raise exception 'تگدر بس تلغي الحجز';
      end if;
      new := old;
      new.status := 'cancelled';
    else
      -- staff: may only change the status
      new.user_id := old.user_id;
      new.place_id := old.place_id;
    end if;
  end if;
  return new;
end;
$$;

create trigger bookings_guard before insert or update on public.bookings
  for each row execute function public.bookings_guard();

-- Create a trip with its ordered stops in one call.
create function public.create_trip(p_title text, p_date date, p_place_ids text[])
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_trip uuid;
begin
  if coalesce(array_length(p_place_ids, 1), 0) = 0 then
    raise exception 'اختار مكان واحد على الأقل';
  end if;
  insert into public.trips (title, trip_date) values (trim(p_title), p_date) returning id into v_trip;
  insert into public.trip_stops (trip_id, place_id, position)
  select v_trip, pid, (ord - 1)::smallint
  from unnest(p_place_ids) with ordinality as t(pid, ord);
  return v_trip;
end;
$$;
