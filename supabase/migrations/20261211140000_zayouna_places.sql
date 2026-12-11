-- Real restaurants and places to go out in Zayouna, from OpenStreetMap (names and locations,
-- © OpenStreetMap contributors, ODbL). Hours and phone numbers only where OSM lists them.
-- They start with no reviews and no photos; price levels are estimates from the kind of place.
insert into public.places
  (id, name, area, category, type_label, price_level, color, tags, moods, hours, phone, lat, lng, price_per_person)
values
  ('nara-zayouna', 'نارة', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.3265, 44.45908, null),
  ('mandi-hadramout-zayouna', 'مندي حضرموت', 'زيونة', 'restaurant'::place_category, 'مطعم مندي يمني', 2, '#C2410C', '{"مندي"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32745, 44.45827, null),
  ('lees-zayouna', 'ليز - فرع زيونة', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32692, 44.45394, null),
  ('faleh-abu-al-amba-zayouna', 'فالح أبو العمبة', 'زيونة', 'restaurant'::place_category, 'فلافل وعمبة', 1, '#C2410C', '{"فلافل","عمبة"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32826, 44.45467, null),
  ('fried-chicken-zayouna', 'فرايد تشكن', 'زيونة', 'restaurant'::place_category, 'دجاج مقلي', 1, '#C2410C', '{"دجاج"}'::text[], '{}'::mood[], '{}'::jsonb, '0770 756 6155', 33.3286, 44.4565, null),
  ('al-ibtisam-zayouna', 'مطعم الابتسام', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.3167, 44.4531, null),
  ('casper-gambinis-zayouna', 'كاسبر آند جامبينيز', 'زيونة', 'restaurant'::place_category, 'مطعم وكافيه', 3, '#C2410C', '{"قهوة"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.31869, 44.44509, null),
  ('kfc-zayouna', 'كنتاكي', 'زيونة', 'restaurant'::place_category, 'دجاج مقلي', 2, '#C2410C', '{"دجاج"}'::text[], '{}'::mood[], '{"1": ["09:00", "23:00"], "2": ["09:00", "23:00"], "3": ["09:00", "23:00"], "4": ["09:00", "23:00"], "5": ["09:00", "23:00"], "6": ["09:00", "23:00"], "7": ["09:00", "23:00"]}'::jsonb, null, 33.32556, 44.46047, null),
  ('tannourine-zayouna', 'مطعم تنورين', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32868, 44.45641, null),
  ('alali-lebanon-zayouna', 'علالي لبنان', 'زيونة', 'restaurant'::place_category, 'مطعم لبناني', 2, '#C2410C', '{"لبناني"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32775, 44.45796, null),
  ('jad-zayouna', 'مطعم جاد', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32473, 44.45111, null),
  ('vibes-zayouna', 'ڤايبز', 'زيونة', 'restaurant'::place_category, 'مطعم وكافيه', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32699, 44.45344, null),
  ('chef-hassan-steakhouse-zayouna', 'شيف حسن ستيك هاوس', 'زيونة', 'restaurant'::place_category, 'ستيك هاوس', 3, '#C2410C', '{"ستيك"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32688, 44.45474, null),
  ('lahm-bi-ajeen-rubaie', 'لحم بعجين الربيعي', 'زيونة', 'restaurant'::place_category, 'لحم بعجين ومعجنات', 1, '#C2410C', '{"لحم بعجين"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.3267, 44.4539, null),
  ('picasso-zayouna', 'مطعم بيكاسو', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.33174, 44.45265, null),
  ('99-grill-zayouna', '99 Grill', 'زيونة', 'restaurant'::place_category, 'مشويات', 2, '#C2410C', '{"مشويات"}'::text[], '{}'::mood[], '{"1": ["09:00", "03:00"], "2": ["09:00", "03:00"], "3": ["09:00", "03:00"], "4": ["09:00", "03:00"], "5": ["09:00", "03:00"], "6": ["09:00", "18:00"], "7": ["09:00", "18:00"]}'::jsonb, null, 33.32863, 44.45645, null),
  ('mandi-bawabat-alyaman-zayouna', 'مندي بوابة اليمن', 'زيونة', 'restaurant'::place_category, 'مطعم مندي يمني', 2, '#C2410C', '{"مندي"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32825, 44.45689, null),
  ('bab-baghdad-zayouna', 'مطعم شارع باب بغداد', 'زيونة', 'restaurant'::place_category, 'مطعم', 2, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.33122, 44.4471, null),
  ('gus-walia-zayouna', 'كص وليّة', 'زيونة', 'restaurant'::place_category, 'كص وشاورما', 1, '#C2410C', '{"كص"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32621, 44.45971, null),
  ('mandi-alwaha-zayouna', 'مندي الواحة', 'زيونة', 'restaurant'::place_category, 'مطعم مندي', 2, '#C2410C', '{"مندي"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.31795, 44.44721, null),
  ('falafel-abu-qamja-zayouna', 'فلافل أبو قمجة', 'زيونة', 'restaurant'::place_category, 'فلافل', 1, '#C2410C', '{"فلافل"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32806, 44.45724, null),
  ('shawarma-alabdali-zayouna', 'شاورما العبدلي', 'زيونة', 'restaurant'::place_category, 'شاورما', 1, '#C2410C', '{"شاورما"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32085, 44.443, null),
  ('super-sauce-zayouna', 'سوبر صوص', 'زيونة', 'restaurant'::place_category, 'وجبات سريعة', 1, '#C2410C', '{}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.32297, 44.45929, null),
  ('baghdad-land-zayouna', 'مدينة ألعاب بغداد', 'زيونة', 'entertainment'::place_category, 'مدينة ألعاب', 2, '#6A3FD1', '{"ألعاب"}'::text[], '{"family"}'::mood[], '{}'::jsonb, '0772 323 2729', 33.33665, 44.45403, null),
  ('zayouna-mall', 'مول زيونة', 'زيونة', 'entertainment'::place_category, 'مول ومطاعم', 2, '#6A3FD1', '{"مول"}'::text[], '{"family"}'::mood[], '{"1": ["11:00", "23:00"], "2": ["11:00", "23:00"], "3": ["11:00", "23:00"], "4": ["11:00", "23:00"], "5": ["11:00", "23:00"], "6": ["11:00", "23:00"], "7": ["11:00", "23:00"]}'::jsonb, '0780 100 0002', 33.3323, 44.45224, null),
  ('iraqi-cinema-zayouna-mall', 'السينما العراقية - مول زيونة', 'زيونة', 'entertainment'::place_category, 'سينما', 2, '#6A3FD1', '{"سينما"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.33268, 44.45206, 10000),
  ('dream-city-mall-zayouna', 'دريم سيتي مول', 'زيونة', 'entertainment'::place_category, 'مول', 2, '#6A3FD1', '{"مول"}'::text[], '{"family"}'::mood[], '{"1": ["11:00", "23:00"], "2": ["11:00", "23:00"], "3": ["11:00", "23:00"], "4": ["11:00", "23:00"], "5": ["11:00", "23:00"], "6": ["11:00", "23:00"], "7": ["11:00", "23:00"]}'::jsonb, null, 33.31816, 44.4447, null),
  ('iraqi-cinema-dream-city', 'السينما العراقية - دريم سيتي مول', 'زيونة', 'entertainment'::place_category, 'سينما', 2, '#6A3FD1', '{"سينما"}'::text[], '{}'::mood[], '{}'::jsonb, null, 33.31813, 44.44446, null),
  ('discovery-club-zayouna', 'ديسكفري كلوب للأطفال', 'زيونة', 'entertainment'::place_category, 'ألعاب أطفال', 2, '#6A3FD1', '{"أطفال"}'::text[], '{"family"}'::mood[], '{}'::jsonb, null, 33.32336, 44.44942, null)
on conflict (id) do nothing;
