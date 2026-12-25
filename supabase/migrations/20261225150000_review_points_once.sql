-- Review points are given once per member and venue. Deleting a review and writing
-- it again gives nothing new; adding the photo or video that was missing still does.
create table private.review_awards (
  user_id uuid not null references auth.users (id) on delete cascade,
  place_id text not null references public.places (id) on delete cascade,
  photo boolean not null default false,
  video boolean not null default false,
  primary key (user_id, place_id)
);
create index review_awards_place_idx on private.review_awards (place_id);
alter table private.review_awards enable row level security;
revoke all on private.review_awards from public, anon, authenticated;

insert into private.review_awards (user_id, place_id, photo, video)
select user_id, place_id, photo_path is not null, video_path is not null from public.reviews;

create or replace function public.reviews_after_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  given private.review_awards;
  earned integer;
begin
  update public.places
     set rating_total = rating_total + new.rating,
         review_count = review_count + 1
   where id = new.place_id;
  perform private.apply_review_aggregates(new, 1);

  -- One review per member and venue, so no other insert can hold this row.
  select * into given from private.review_awards
   where user_id = new.user_id and place_id = new.place_id for update;
  earned := case when found then 0 else 20 end
    + case when new.photo_path is not null and not coalesce(given.photo, false) then 10 else 0 end
    + case when new.video_path is not null and not coalesce(given.video, false) then 30 else 0 end;
  insert into private.review_awards as a (user_id, place_id, photo, video)
  values (new.user_id, new.place_id, new.photo_path is not null, new.video_path is not null)
  on conflict (user_id, place_id) do update
    set photo = a.photo or excluded.photo, video = a.video or excluded.video;

  if earned > 0 then
    insert into public.points_ledger (user_id, amount, reason, review_id)
    values (new.user_id, earned, 'review', new.id);
    update public.profiles set points = points + earned where id = new.user_id;
  end if;
  return new;
end;
$$;
