-- Applied to the live project on 2026-12-21 (admin_panel); the file was missing here.
create table public.categories (
  id text primary key check (id ~ '^[a-z][a-z0-9_]{1,39}$'),
  name_ar text not null check (length(btrim(name_ar)) between 1 and 40),
  singular_ar text not null check (length(btrim(singular_ar)) between 1 and 40),
  name_en text not null check (length(btrim(name_en)) between 1 and 40),
  singular_en text not null check (length(btrim(singular_en)) between 1 and 40),
  icon text not null default 'place' check (icon ~ '^[a-z_]{1,30}$'),
  position integer not null default 100,
  active boolean not null default true
);
insert into public.categories (id, name_ar, singular_ar, name_en, singular_en, icon, position) values
  ('restaurant', 'مطاعم', 'مطعم', 'Restaurants', 'Restaurant', 'restaurant', 1),
  ('cafe', 'كافيهات', 'كافيه', 'Cafés', 'Café', 'cafe', 2),
  ('entertainment', 'ترفيه', 'ترفيه', 'Entertainment', 'Entertainment', 'games', 3),
  ('health_beauty', 'صحة وجمال', 'صحة وجمال', 'Health & beauty', 'Health & beauty', 'spa', 4);
alter table public.categories enable row level security;
create policy "categories are readable" on public.categories for select to anon, authenticated using (true);
revoke all on public.categories from anon, authenticated;
grant select on public.categories to anon, authenticated;

drop function public.admin_add_place(text,text,public.place_category,double precision,double precision,integer,text);
alter table public.places alter column category type text using category::text;
alter table public.places add constraint places_category_fkey foreign key (category) references public.categories(id);
alter table public.places add column sort_order integer;

create function public.admin_add_place(p_name text, p_area text, p_category text,
 p_lat double precision, p_lng double precision, p_price integer, p_phone text)
returns text language plpgsql security definer set search_path='' as $$
declare
  new_id text:=gen_random_uuid()::text;
  label text:=btrim(p_name);
  district text:=btrim(p_area);
  tel text:=nullif(btrim(p_phone),'');
  kind text:=(select singular_ar from public.categories where id=p_category and active);
begin
  perform private.require_admin();
  if coalesce(length(label),0) not between 1 and 100 or
     coalesce(length(district),0) not between 1 and 80 or
     kind is null or p_price is null or p_price not between 1 and 3 or
     p_lat is null or p_lat not between -85 and 85 or p_lng is null or p_lng not between -180 and 180 or
     (tel is not null and tel !~ '^[+]?[0-9 ()-]{7,22}$') then
    raise exception 'invalid venue' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(lower(label),0));
  if exists(select 1 from public.places where is_active and not is_demo and lower(btrim(name))=lower(label)
    and abs(lat-p_lat)<0.0002 and abs(lng-p_lng)<0.0002) then
    raise exception 'duplicate venue' using errcode='23505';
  end if;
  insert into public.places(id,name,area,category,type_label,lat,lng,price_level,phone)
    values(new_id,label,district,p_category,kind,p_lat,p_lng,p_price,tel);
  return new_id;
end $$;

create function public.admin_places() returns setof public.places
language plpgsql stable security definer set search_path='' as $$
begin
  perform private.require_admin();
  return query select * from public.places order by sort_order nulls last, featured desc, created_at desc;
end $$;

create function public.admin_save_place(p_id text, p jsonb) returns text
language plpgsql security definer set search_path='' as $$
declare
  r public.places;
  clean jsonb;
begin
  perform private.require_admin();
  select coalesce(jsonb_object_agg(key,value),'{}'::jsonb) into clean from jsonb_each(p) where key in
    ('name','area','category','type_label','price_level','price_per_person','phone','whatsapp','lat','lng',
     'tags','moods','amenities','wifi_mbps','hours','gallery','featured','is_active');
  if p_id is null then
    r.id:=gen_random_uuid()::text; r.price_level:=2; r.tags:='{}'; r.moods:='{}'; r.amenities:='{}';
    r.gallery:='{}'; r.hours:='{}'::jsonb; r.featured:=false; r.is_active:=false; r.is_demo:=false;
  else
    select * into r from public.places where id=p_id for update;
    if not found then raise exception 'المكان مو موجود' using errcode='22023'; end if;
  end if;
  r:=jsonb_populate_record(r,clean);
  r.name:=btrim(r.name); r.area:=btrim(r.area);
  r.phone:=nullif(btrim(r.phone),''); r.whatsapp:=nullif(btrim(r.whatsapp),'');
  r.type_label:=coalesce(nullif(btrim(r.type_label),''),(select singular_ar from public.categories where id=r.category));
  if coalesce(length(r.name),0) not between 1 and 100 then raise exception 'اكتب اسم المكان' using errcode='22023'; end if;
  if coalesce(length(r.area),0) not between 1 and 80 then raise exception 'اكتب المنطقة' using errcode='22023'; end if;
  if not exists(select 1 from public.categories where id=r.category) then raise exception 'اختار التصنيف' using errcode='22023'; end if;
  if length(r.type_label)>60 then raise exception 'نوع المكان طويل' using errcode='22023'; end if;
  if (r.lat is null)<>(r.lng is null) or r.lat not between -85 and 85 or r.lng not between -180 and 180 then
    raise exception 'الموقع غير صحيح' using errcode='22023'; end if;
  if r.phone !~ '^[+]?[0-9 ()-]{7,22}$' or r.whatsapp !~ '^[+]?[0-9 ()-]{7,22}$' then
    raise exception 'تحقق من رقم الهاتف أو الواتساب' using errcode='22023'; end if;
  if r.gallery is null or cardinality(r.gallery)>10 or exists(select 1 from unnest(r.gallery) u where u is null or u !~ '^https://') then
    raise exception 'الصور غير صحيحة (لحد ١٠)' using errcode='22023'; end if;
  if r.is_active and r.is_demo then raise exception 'هذا مكان تجريبي، ما ينعرض بالتطبيق' using errcode='22023'; end if;
  if r.is_active and r.lat is null then raise exception 'حدد الموقع قبل ما تظهر المكان' using errcode='22023'; end if;
  insert into public.places(id,name,area,category,type_label,price_level,price_per_person,phone,whatsapp,lat,lng,
      tags,moods,amenities,wifi_mbps,hours,gallery,cover_url,photo_count,featured,is_active)
    values(r.id,r.name,r.area,r.category,r.type_label,r.price_level,r.price_per_person,r.phone,r.whatsapp,r.lat,r.lng,
      r.tags,r.moods,r.amenities,r.wifi_mbps,r.hours,r.gallery,r.gallery[1],cardinality(r.gallery),r.featured,r.is_active)
  on conflict (id) do update set name=excluded.name,area=excluded.area,category=excluded.category,
    type_label=excluded.type_label,price_level=excluded.price_level,price_per_person=excluded.price_per_person,
    phone=excluded.phone,whatsapp=excluded.whatsapp,lat=excluded.lat,lng=excluded.lng,tags=excluded.tags,
    moods=excluded.moods,amenities=excluded.amenities,wifi_mbps=excluded.wifi_mbps,hours=excluded.hours,
    featured=excluded.featured,is_active=excluded.is_active,
    gallery=case when clean ? 'gallery' then excluded.gallery else public.places.gallery end,
    cover_url=case when clean ? 'gallery' then excluded.cover_url else public.places.cover_url end,
    photo_count=case when clean ? 'gallery' then excluded.photo_count else public.places.photo_count end;
  return r.id;
end $$;

create function public.admin_order_places(p_ids text[]) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform private.require_admin();
  if p_ids is null then raise exception 'invalid order' using errcode='22023'; end if;
  update public.places p set sort_order=array_position(p_ids,p.id)
    where p.sort_order is distinct from array_position(p_ids,p.id);
end $$;

create function public.admin_save_category(p jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare c public.categories;
begin
  perform private.require_admin();
  c:=jsonb_populate_record(null::public.categories,p);
  if c.active is false and exists(select 1 from public.places where category=c.id and is_active) then
    raise exception 'أكو أماكن ظاهرة بهذا التصنيف. انقلها أو اخفيها أول' using errcode='22023'; end if;
  insert into public.categories values(c.id,btrim(c.name_ar),btrim(c.singular_ar),btrim(c.name_en),btrim(c.singular_en),
      coalesce(c.icon,'place'),coalesce(c.position,100),coalesce(c.active,true))
  on conflict (id) do update set name_ar=excluded.name_ar,singular_ar=excluded.singular_ar,name_en=excluded.name_en,
    singular_en=excluded.singular_en,icon=excluded.icon,position=excluded.position,active=excluded.active;
end $$;

create table public.app_settings (
  id integer primary key default 1 check (id=1),
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data)='object' and pg_column_size(data)<32768),
  updated_at timestamptz not null default now()
);
insert into public.app_settings default values;
alter table public.app_settings enable row level security;
create policy "settings are readable" on public.app_settings for select to anon, authenticated using (true);
revoke all on public.app_settings from anon, authenticated;
grant select on public.app_settings to anon, authenticated;

create function public.admin_save_settings(p jsonb) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform private.require_admin();
  if p is null or jsonb_typeof(p)<>'object'
     or (p ? 'accent' and coalesce(p->>'accent','') !~ '^#[0-9A-Fa-f]{6}$')
     or (p ? 'sections' and jsonb_typeof(p->'sections')<>'array')
     or (p ? 'banners' and jsonb_typeof(p->'banners')<>'array') then
    raise exception 'الإعدادات غير صحيحة' using errcode='22023';
  end if;
  update public.app_settings set data=p, updated_at=now() where id=1;
end $$;

do $$ declare f text; begin
  foreach f in array array['admin_add_place(text,text,text,double precision,double precision,integer,text)',
    'admin_places()','admin_save_place(text,jsonb)','admin_order_places(text[])','admin_save_category(jsonb)','admin_save_settings(jsonb)'] loop
    execute 'revoke all on function public.'||f||' from public, anon';
    execute 'grant execute on function public.'||f||' to authenticated';
  end loop;
end $$;
notify pgrst, 'reload schema';
