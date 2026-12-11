-- v2: opening hours & amenities, menus, review aspects & highlights, owner replies,
-- offers with QR codes, verified visits, place analytics, events, friends & leaderboard.

-- ================================================================ places
alter table public.places
  add column if not exists hours jsonb not null default '{}'::jsonb,       -- {"1":["12:00","00:00"], … "7":[…]} ISO weekday → [open, close]; close ≤ open = after midnight
  add column if not exists amenities text[] not null default '{}',
  add column if not exists wifi_mbps smallint check (wifi_mbps between 1 and 2000),
  add column if not exists price_per_person integer check (price_per_person between 0 and 1000000),
  add column if not exists food_total integer not null default 0,
  add column if not exists food_count integer not null default 0,
  add column if not exists service_total integer not null default 0,
  add column if not exists service_count integer not null default 0,
  add column if not exists ambience_total integer not null default 0,
  add column if not exists ambience_count integer not null default 0,
  add column if not exists value_total integer not null default 0,
  add column if not exists value_count integer not null default 0,
  add column if not exists liked_counts jsonb not null default '{}'::jsonb,
  add column if not exists disliked_counts jsonb not null default '{}'::jsonb;

alter table public.places drop constraint if exists places_amenities_known;
alter table public.places add constraint places_amenities_known check (
  amenities <@ array['wifi','generator','parking','family','shisha','outlets','prayer','outdoor','kids','screen']::text[]
);

-- staff edit hours, services and prices (aggregates stay server-side)
grant update (hours, amenities, wifi_mbps, price_per_person) on public.places to authenticated;

-- ================================================================ menus
create table if not exists public.menu_items (
  id uuid primary key default gen_random_uuid(),
  place_id text not null references public.places(id) on delete cascade,
  section text not null default 'المنيو' check (char_length(section) between 1 and 40),
  name text not null check (char_length(name) between 1 and 80),
  description text check (char_length(description) <= 200),
  price integer check (price between 0 and 10000000),
  photo_url text,
  popular boolean not null default false,
  position smallint not null default 0,
  available boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists menu_items_place_idx on public.menu_items (place_id, position);
alter table public.menu_items enable row level security;
create policy "menus are readable" on public.menu_items for select to anon, authenticated using (true);
create policy "staff add menu items" on public.menu_items for insert to authenticated with check (private.is_place_member(place_id));
create policy "staff edit menu items" on public.menu_items for update to authenticated using (private.is_place_member(place_id)) with check (private.is_place_member(place_id));
create policy "staff delete menu items" on public.menu_items for delete to authenticated using (private.is_place_member(place_id));

-- ================================================================ offers & QR redemptions
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  place_id text not null references public.places(id) on delete cascade,
  title text not null check (char_length(title) between 3 and 80),
  details text check (char_length(details) <= 300),
  min_points integer not null default 0 check (min_points >= 0),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists offers_place_idx on public.offers (place_id);
alter table public.offers enable row level security;
create policy "offers are readable" on public.offers for select to anon, authenticated using (true);
create policy "staff add offers" on public.offers for insert to authenticated with check (private.is_place_member(place_id));
create policy "staff edit offers" on public.offers for update to authenticated using (private.is_place_member(place_id)) with check (private.is_place_member(place_id));
create policy "staff delete offers" on public.offers for delete to authenticated using (private.is_place_member(place_id));

create table if not exists public.redemptions (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid references public.offers(id) on delete set null,
  place_id text not null references public.places(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  code text not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '10 minutes',
  redeemed_at timestamptz,
  redeemed_by uuid references auth.users(id) on delete set null
);
create unique index if not exists redemptions_open_code on public.redemptions (code) where redeemed_at is null;
create index if not exists redemptions_user_idx on public.redemptions (user_id, created_at desc);
create index if not exists redemptions_place_idx on public.redemptions (place_id, redeemed_at);
create index if not exists redemptions_offer_idx on public.redemptions (offer_id);
create index if not exists redemptions_redeemed_by_idx on public.redemptions (redeemed_by);
alter table public.redemptions enable row level security;
-- written only by claim_offer / redeem_code
create policy "guests and staff read redemptions" on public.redemptions for select to authenticated
  using (user_id = (select auth.uid()) or private.is_place_member(place_id));

-- ================================================================ reviews: aspects, likes, verified visits
alter table public.reviews
  add column if not exists food smallint check (food between 1 and 5),
  add column if not exists service smallint check (service between 1 and 5),
  add column if not exists ambience smallint check (ambience between 1 and 5),
  add column if not exists value smallint check (value between 1 and 5),
  add column if not exists liked text[] not null default '{}' check (cardinality(liked) <= 8),
  add column if not exists disliked text[] not null default '{}' check (cardinality(disliked) <= 8),
  add column if not exists verified boolean not null default false;

grant insert (food, service, ambience, value, liked, disliked) on public.reviews to authenticated;
grant update (food, service, ambience, value, liked, disliked) on public.reviews to authenticated;

create or replace function private.bump_counts(counts jsonb, tags text[], delta integer)
returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  t text;
begin
  if tags is null then
    return counts;
  end if;
  foreach t in array tags loop
    counts := jsonb_set(counts, array[t], to_jsonb(greatest(0, coalesce((counts ->> t)::integer, 0) + delta)));
  end loop;
  return counts;
end;
$$;

-- add (sign = 1) or remove (sign = -1) one review's aspects and tags from its place
create or replace function private.apply_review_aggregates(r public.reviews, sign integer)
returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.places set
    food_total = greatest(0, food_total + sign * coalesce(r.food, 0)),
    food_count = greatest(0, food_count + sign * (r.food is not null)::integer),
    service_total = greatest(0, service_total + sign * coalesce(r.service, 0)),
    service_count = greatest(0, service_count + sign * (r.service is not null)::integer),
    ambience_total = greatest(0, ambience_total + sign * coalesce(r.ambience, 0)),
    ambience_count = greatest(0, ambience_count + sign * (r.ambience is not null)::integer),
    value_total = greatest(0, value_total + sign * coalesce(r.value, 0)),
    value_count = greatest(0, value_count + sign * (r.value is not null)::integer),
    liked_counts = private.bump_counts(liked_counts, r.liked, sign),
    disliked_counts = private.bump_counts(disliked_counts, r.disliked, sign)
  where id = r.place_id;
end;
$$;

create or replace function public.reviews_before_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.user_id := auth.uid();
  select display_name into new.author_name from public.profiles where id = new.user_id;
  new.author_name := coalesce(new.author_name, 'ضيف');
  -- "زيارة مؤكدة": a confirmed past booking, or a redeemed offer at this place
  new.verified := exists (
      select 1 from public.bookings b
      where b.user_id = new.user_id and b.place_id = new.place_id
        and b.status = 'confirmed' and b.booking_date <= current_date
    ) or exists (
      select 1 from public.redemptions x
      where x.user_id = new.user_id and x.place_id = new.place_id and x.redeemed_at is not null
    );
  return new;
end;
$$;

create or replace function public.reviews_before_update()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.user_id := old.user_id;
  new.place_id := old.place_id;
  new.author_name := old.author_name;
  new.verified := old.verified;
  return new;
end;
$$;
drop trigger if exists reviews_before_update on public.reviews;
create trigger reviews_before_update before update on public.reviews
  for each row execute function public.reviews_before_update();

create or replace function public.reviews_after_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  earned integer := 20
    + case when new.photo_path is not null then 10 else 0 end
    + case when new.video_path is not null then 30 else 0 end;
begin
  update public.places
     set rating_total = rating_total + new.rating,
         review_count = review_count + 1
   where id = new.place_id;
  perform private.apply_review_aggregates(new, 1);

  insert into public.points_ledger (user_id, amount, reason, review_id)
  values (new.user_id, earned, 'review', new.id);
  update public.profiles set points = points + earned where id = new.user_id;
  return new;
end;
$$;

create or replace function public.reviews_after_update()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.rating <> old.rating then
    update public.places
       set rating_total = rating_total - old.rating + new.rating
     where id = new.place_id;
  end if;
  perform private.apply_review_aggregates(old, -1);
  perform private.apply_review_aggregates(new, 1);
  return new;
end;
$$;

create or replace function public.reviews_after_delete()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.places
     set rating_total = greatest(rating_total - old.rating, 0),
         review_count = greatest(review_count - 1, 0)
   where id = old.place_id;
  perform private.apply_review_aggregates(old, -1);
  return old;
end;
$$;

-- ================================================================ owner replies to reviews
create table if not exists public.review_replies (
  review_id uuid primary key references public.reviews(id) on delete cascade,
  place_id text not null references public.places(id) on delete cascade,
  body text not null check (char_length(body) between 2 and 1000),
  author_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists review_replies_place_idx on public.review_replies (place_id);
create index if not exists review_replies_author_idx on public.review_replies (author_id);
alter table public.review_replies enable row level security;
create policy "replies are readable" on public.review_replies for select to anon, authenticated using (true);
create policy "staff reply" on public.review_replies for insert to authenticated with check (private.is_place_member(place_id));
create policy "staff edit reply" on public.review_replies for update to authenticated using (private.is_place_member(place_id)) with check (private.is_place_member(place_id));
create policy "staff delete reply" on public.review_replies for delete to authenticated using (private.is_place_member(place_id));

create or replace function public.review_replies_fill()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  select place_id into new.place_id from public.reviews where id = new.review_id;
  new.author_id := auth.uid();
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;
drop trigger if exists review_replies_fill on public.review_replies;
create trigger review_replies_fill before insert or update on public.review_replies
  for each row execute function public.review_replies_fill();

-- ================================================================ place analytics
create table if not exists public.place_events (
  id bigint generated always as identity primary key,
  place_id text not null references public.places(id) on delete cascade,
  kind text not null check (kind in ('view','call','whatsapp','directions','menu','taxi','share')),
  user_id uuid default auth.uid() references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists place_events_place_idx on public.place_events (place_id, created_at);
create index if not exists place_events_user_idx on public.place_events (user_id);
alter table public.place_events enable row level security;
-- anyone may record a tap; only place_stats() reads them
create policy "record place events" on public.place_events for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));

-- ================================================================ events (matches, music nights, openings)
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  place_id text not null references public.places(id) on delete cascade,
  kind text not null default 'other' check (kind in ('match','music','opening','other')),
  title text not null check (char_length(title) between 3 and 100),
  details text check (char_length(details) <= 300),
  starts_at timestamptz not null,
  created_at timestamptz not null default now()
);
create index if not exists events_starts_idx on public.events (starts_at);
create index if not exists events_place_idx on public.events (place_id);
alter table public.events enable row level security;
create policy "events are readable" on public.events for select to anon, authenticated using (true);
create policy "staff add events" on public.events for insert to authenticated with check (private.is_place_member(place_id));
create policy "staff edit events" on public.events for update to authenticated using (private.is_place_member(place_id)) with check (private.is_place_member(place_id));
create policy "staff delete events" on public.events for delete to authenticated using (private.is_place_member(place_id));

-- ================================================================ friends
create or replace function private.new_friend_code()
returns text language plpgsql volatile set search_path = '' as $$
declare
  c text;
begin
  loop
    c := (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::integer, 1), '')
          from generate_series(1, 6));
    exit when not exists (select 1 from public.profiles where friend_code = c);
  end loop;
  return c;
end;
$$;

alter table public.profiles add column if not exists friend_code text;
update public.profiles set friend_code = private.new_friend_code() where friend_code is null;
create unique index if not exists profiles_friend_code_key on public.profiles (friend_code);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name, friend_code)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
             nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
             'ضيف'),
    private.new_friend_code()
  );
  return new;
end;
$$;

create table if not exists public.follows (
  follower_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  followee_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);
create index if not exists follows_followee_idx on public.follows (followee_id);
alter table public.follows enable row level security;
create policy "see own follows" on public.follows for select to authenticated
  using (follower_id = (select auth.uid()) or followee_id = (select auth.uid()));
create policy "follow someone" on public.follows for insert to authenticated with check (follower_id = (select auth.uid()));
create policy "unfollow" on public.follows for delete to authenticated using (follower_id = (select auth.uid()));

-- ================================================================ RPCs
create or replace function public.claim_offer(p_offer_id uuid)
returns public.redemptions language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  o public.offers;
  pts integer;
  r public.redemptions;
  c text;
  tries integer := 0;
begin
  if uid is null then
    raise exception 'سجّل دخول أول';
  end if;
  select * into o from public.offers
   where id = p_offer_id and active and starts_at <= now() and (ends_at is null or ends_at > now());
  if not found then
    raise exception 'هذا العرض خلص';
  end if;
  select points into pts from public.profiles where id = uid;
  if coalesce(pts, 0) < o.min_points then
    raise exception 'هذا العرض يحتاج % نقطة', o.min_points;
  end if;
  if exists (select 1 from public.redemptions
              where user_id = uid and offer_id = o.id and redeemed_at >= date_trunc('day', now())) then
    raise exception 'استخدمت هذا العرض اليوم، ترجعله باچر';
  end if;
  -- reuse a code that is still valid
  select * into r from public.redemptions
   where user_id = uid and offer_id = o.id and redeemed_at is null and expires_at > now()
   order by created_at desc limit 1;
  if found then
    return r;
  end if;
  loop
    c := (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::integer, 1), '')
          from generate_series(1, 6));
    begin
      insert into public.redemptions (offer_id, place_id, user_id, code)
      values (o.id, o.place_id, uid, c)
      returning * into r;
      return r;
    exception when unique_violation then
      tries := tries + 1;
      if tries > 5 then
        raise;
      end if;
    end;
  end loop;
end;
$$;

-- what a code is for, before the cashier confirms it
create or replace function public.peek_code(p_code text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r public.redemptions;
begin
  select * into r from public.redemptions
   where code = upper(trim(p_code)) and redeemed_at is null
   order by created_at desc limit 1;
  if not found then
    raise exception 'الكود مو صحيح أو انمسح قبل';
  end if;
  if not private.is_place_member(r.place_id) then
    raise exception 'هذا الكود مال مكان ثاني';
  end if;
  return jsonb_build_object(
    'code', r.code,
    'place_id', r.place_id,
    'expired', r.expires_at < now(),
    'customer', coalesce((select display_name from public.profiles where id = r.user_id), 'ضيف'),
    'offer', coalesce((select title from public.offers where id = r.offer_id), 'زيارة')
  );
end;
$$;

create or replace function public.redeem_code(p_code text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r public.redemptions;
begin
  select * into r from public.redemptions
   where code = upper(trim(p_code)) and redeemed_at is null
   order by created_at desc limit 1
   for update;
  if not found then
    raise exception 'الكود مو صحيح أو انمسح قبل';
  end if;
  if not private.is_place_member(r.place_id) then
    raise exception 'هذا الكود مال مكان ثاني';
  end if;
  if r.expires_at < now() then
    raise exception 'الكود خلص وقته، خلي الزبون يطلّع كود جديد';
  end if;
  update public.redemptions set redeemed_at = now(), redeemed_by = auth.uid() where id = r.id;
  insert into public.points_ledger (user_id, amount, reason) values (r.user_id, 20, 'visit');
  update public.profiles set points = points + 20 where id = r.user_id;
  return jsonb_build_object(
    'customer', coalesce((select display_name from public.profiles where id = r.user_id), 'ضيف'),
    'offer', coalesce((select title from public.offers where id = r.offer_id), 'زيارة')
  );
end;
$$;

create or replace function public.place_stats(p_place_id text, p_days integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  since timestamptz := now() - make_interval(days => p_days);
  prev timestamptz := now() - make_interval(days => 2 * p_days);
begin
  if not private.is_place_member(p_place_id) then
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

create or replace function public.leaderboard_month()
returns table (user_id uuid, display_name text, points bigint, rank bigint)
language sql stable security definer set search_path = '' as $$
  with m as (
    select l.user_id, sum(l.amount)::bigint as pts
      from public.points_ledger l
     where l.created_at >= date_trunc('month', now())
     group by l.user_id
  ), ranked as (
    select m.user_id, m.pts, rank() over (order by m.pts desc) as rnk from m
  )
  select r.user_id, p.display_name, r.pts, r.rnk
    from ranked r join public.profiles p on p.id = r.user_id
   where r.rnk <= 10 or r.user_id = auth.uid()
   order by r.rnk, p.display_name;
$$;

-- ================================================================ privileges
revoke execute on function public.claim_offer(uuid), public.peek_code(text), public.redeem_code(text),
  public.place_stats(text, integer), public.leaderboard_month() from public, anon;
grant execute on function public.claim_offer(uuid), public.peek_code(text), public.redeem_code(text),
  public.place_stats(text, integer), public.leaderboard_month() to authenticated;

revoke execute on function public.reviews_before_insert(), public.reviews_before_update(), public.reviews_after_insert(),
  public.reviews_after_update(), public.reviews_after_delete(), public.review_replies_fill(), public.handle_new_user()
  from public, anon, authenticated;
revoke execute on function private.apply_review_aggregates(public.reviews, integer), private.bump_counts(jsonb, text[], integer),
  private.new_friend_code() from public, anon, authenticated;
