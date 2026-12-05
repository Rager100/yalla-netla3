-- =====================================================================
-- يلا نطلع — core schema
-- =====================================================================

create type public.place_category as enum ('restaurant', 'cafe', 'entertainment');
create type public.mood as enum ('family', 'youth', 'romantic', 'work', 'night');
create type public.booking_status as enum ('pending', 'confirmed', 'cancelled');
create type public.member_role as enum ('owner', 'staff');

-- ---------------------------------------------------------------------
-- Profiles: one row per auth user, created automatically on sign-up.
-- ---------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'ضيف' check (char_length(display_name) between 1 and 40),
  avatar_url text,
  points integer not null default 0 check (points >= 0),
  notifications boolean not null default true,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Places
-- ---------------------------------------------------------------------
create table public.places (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  name text not null,
  area text not null,
  category public.place_category not null,
  type_label text not null,
  price_level smallint not null default 2 check (price_level between 1 and 3),
  open_until text,
  rating_total numeric(12, 1) not null default 0 check (rating_total >= 0),
  review_count integer not null default 0 check (review_count >= 0),
  rating numeric(2, 1) generated always as (
    case when review_count > 0 then round(rating_total / review_count, 1) else 0 end
  ) stored,
  color text not null default '#333333' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  cover_url text,
  photo_count integer not null default 0,
  tags text[] not null default '{}',
  moods public.mood[] not null default '{}',
  phone text,
  whatsapp text,
  lat double precision,
  lng double precision,
  -- position on the illustrative in-app map, in percent
  map_x real not null default 50 check (map_x between 0 and 100),
  map_y real not null default 50 check (map_y between 0 and 100),
  featured boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create index places_category_idx on public.places (category) where is_active;
create index places_featured_idx on public.places (featured) where is_active and featured;

-- Restaurant / venue staff who manage a place (owner dashboard).
create table public.place_members (
  place_id text not null references public.places (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.member_role not null default 'staff',
  created_at timestamptz not null default now(),
  primary key (place_id, user_id)
);
create index place_members_user_idx on public.place_members (user_id);

-- ---------------------------------------------------------------------
-- Reviews (one per user per place) and the points ledger
-- ---------------------------------------------------------------------
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  place_id text not null references public.places (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  author_name text not null,
  rating smallint not null check (rating between 1 and 5),
  body text not null check (char_length(body) between 10 and 2000),
  photo_path text,
  video_path text,
  created_at timestamptz not null default now(),
  unique (user_id, place_id)
);
create index reviews_place_idx on public.reviews (place_id, created_at desc);

create table public.points_ledger (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  amount integer not null,
  reason text not null,
  review_id uuid references public.reviews (id) on delete set null,
  created_at timestamptz not null default now()
);
create index points_ledger_user_idx on public.points_ledger (user_id, created_at desc);

-- ---------------------------------------------------------------------
-- Favorites, saved lists, trips, bookings
-- ---------------------------------------------------------------------
create table public.favorites (
  user_id uuid not null references auth.users (id) on delete cascade,
  place_id text not null references public.places (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, place_id)
);

create table public.saved_lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  created_at timestamptz not null default now()
);
create index saved_lists_user_idx on public.saved_lists (user_id);

create table public.saved_list_places (
  list_id uuid not null references public.saved_lists (id) on delete cascade,
  place_id text not null references public.places (id) on delete cascade,
  position smallint not null default 0,
  primary key (list_id, place_id)
);

create table public.trips (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 80),
  trip_date date not null,
  created_at timestamptz not null default now()
);
create index trips_user_idx on public.trips (user_id, trip_date);

create table public.trip_stops (
  trip_id uuid not null references public.trips (id) on delete cascade,
  place_id text not null references public.places (id) on delete cascade,
  position smallint not null,
  primary key (trip_id, position)
);
create index trip_stops_place_idx on public.trip_stops (place_id);

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  place_id text not null references public.places (id) on delete cascade,
  booking_date date not null,
  booking_time time not null,
  people smallint not null check (people between 1 and 20),
  status public.booking_status not null default 'pending',
  note text check (char_length(note) <= 300),
  created_at timestamptz not null default now()
);
create index bookings_user_idx on public.bookings (user_id, booking_date);
create index bookings_place_idx on public.bookings (place_id, booking_date);
