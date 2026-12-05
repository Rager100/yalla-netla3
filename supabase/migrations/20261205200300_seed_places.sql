-- Starter places (Baghdad). rating_total = rating × review_count so the average matches.
insert into public.places
  (id, name, area, category, type_label, price_level, open_until, rating_total, review_count, color, photo_count, tags, moods, phone, whatsapp, lat, lng, map_x, map_y, featured)
values
  ('grill-karrada', 'مشويات على الفحم', 'الكرادة', 'restaurant', 'مطعم عراقي', 2, '12 بالليل', 6076.0, 1240, '#B5654A', 24,
   '{عائلي,"جلسات خارجية",باركينگ,مولّدة}', '{family,youth}', '+9647700000001', '9647700000001', 33.3065, 44.4290, 31, 43, true),
  ('tigris-cafe', 'كافيه على دجلة', 'الجادرية', 'cafe', 'كافيه', 2, '1 بالليل', 4128.0, 860, '#3E7C8C', 18,
   '{"إطلالة على النهر","واي فاي",هادئ}', '{romantic,work}', '+9647700000002', '9647700000002', 33.2770, 44.3810, 38, 62, true),
  ('sham-restaurant', 'مطعم الشام', 'الكرادة', 'restaurant', 'مطعم شامي', 2, '11 بالليل', 2438.0, 530, '#8C6A3E', 12,
   '{عائلي,توصيل}', '{family}', '+9647700000003', '9647700000003', 33.3010, 44.4350, 64, 60, false),
  ('escape-mansour', 'غرفة هروب', 'المنصور', 'entertainment', 'ترفيه', 3, '2 بالليل', 1457.0, 310, '#6A5AA8', 9,
   '{مجموعات,"حجز مسبق"}', '{youth,night}', '+9647700000004', '9647700000004', 33.3240, 44.3420, 67, 38, false),
  ('study-cafe-arasat', 'كافيه الدراسة', 'عرصات الهندية', 'cafe', 'كافيه', 1, '12 بالليل', 1890.0, 420, '#2F6B4F', 7,
   '{"واي فاي",شواحن,هادئ}', '{work}', '+9647700000005', '9647700000005', 33.2990, 44.4180, 50, 25, false),
  ('rooftop-zayouna', 'سطح زيونة', 'زيونة', 'restaurant', 'مطعم وسهرة', 3, '3 الفجر', 1210.0, 275, '#A8455A', 15,
   '{موسيقى,"جلسات خارجية"}', '{night,romantic,youth}', '+9647700000006', '9647700000006', 33.3330, 44.4560, 80, 20, false)
on conflict (id) do nothing;
