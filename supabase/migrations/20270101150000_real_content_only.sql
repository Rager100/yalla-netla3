-- Only real information in the app (owner: "remove everything fake").

-- 1. Price levels were estimates from the kind of place. Unknown is now null, and the
--    app shows nothing. The old values stay in a private backup.
create table if not exists private.backup_20270101_price_levels as
  select id, price_level from public.places;
alter table private.backup_20270101_price_levels enable row level security;
alter table public.places alter column price_level drop not null;
alter table public.places alter column price_level drop default;
update public.places set price_level = null where price_per_person is null;

do $$
declare src text;
begin
  select pg_get_functiondef('public.admin_save_place(text,jsonb)'::regprocedure) into src;
  if position('r.price_level:=2;' in src) = 0 then raise exception 'admin_save_place changed'; end if;
  execute replace(src, 'r.price_level:=2;', 'r.price_level:=null;');
  select pg_get_functiondef('public.admin_add_place(text,text,text,double precision,double precision,integer,text)'::regprocedure) into src;
  if position('p_price is null or p_price not between 1 and 3' in src) = 0 then raise exception 'admin_add_place changed'; end if;
  execute replace(src, 'p_price is null or p_price not between 1 and 3', 'p_price not between 1 and 3');
end $$;

-- 2. The made-up sample venues, with their menus, offers, events and trial bookings.
--    Rooftop Zayouna stays, hidden from guests: App Review's venue account uses it.
create table if not exists private.backup_20270101_demo_place_events as
  select e.* from public.place_events e join public.places p on p.id = e.place_id where p.is_demo;
alter table private.backup_20270101_demo_place_events enable row level security;
delete from public.places where is_demo and id in
  ('study-cafe-arasat', 'grill-karrada', 'sham-restaurant', 'tigris-cafe', 'escape-mansour');

-- 3. A home card called "Karrada" opened a venue in Zayouna.
create table if not exists private.backup_20270101_app_settings as select * from public.app_settings;
alter table private.backup_20270101_app_settings enable row level security;
update public.app_settings s set data = jsonb_set(s.data, '{sections}', (
  select jsonb_agg(case when sec->>'id' = 'areas' and jsonb_typeof(sec->'cards') = 'array'
    then jsonb_set(sec, '{cards}', coalesce((select jsonb_agg(c order by n)
      from jsonb_array_elements(sec->'cards') with ordinality x(c, n)
      where not (c->>'title' = 'الكرادة' and c->>'place_id' = 'gus-walia-zayouna')), '[]'::jsonb))
    else sec end order by i)
  from jsonb_array_elements(s.data->'sections') with ordinality t(sec, i)))
where s.id = 1 and jsonb_typeof(s.data->'sections') = 'array' and jsonb_array_length(s.data->'sections') > 0;

-- 4. Mulino, Yarmouk. Name, position, phone and kind from its public place page (Snapchat).
insert into public.places (id, name, area, category, type_label, color, tags, phone, lat, lng)
values ('mulino-yarmouk', 'مولينو | Mulino', 'اليرموك', 'restaurant', 'مطعم بيتزا', '#C2410C',
  '{"بيتزا"}', '0772 312 2229', 33.2944799, 44.3412009)
on conflict (id) do nothing;

-- 5. "Verified visit" on a review needs a visit the venue marked, not just a confirmed booking.
do $$
declare src text;
begin
  select pg_get_functiondef('public.reviews_before_insert()'::regprocedure) into src;
  if position('and b.status = ''confirmed'' and b.booking_date <= current_date' in src) = 0 then
    raise exception 'reviews_before_insert changed';
  end if;
  execute replace(src, 'and b.status = ''confirmed'' and b.booking_date <= current_date', 'and b.attended_at is not null');
end $$;
