-- v2 demo data for the six seed places: hours, services, prices, review aspects,
-- menus, offers and upcoming events. Replace with real data before launch.

update public.places set
  hours = '{"1":["12:00","00:00"],"2":["12:00","00:00"],"3":["12:00","00:00"],"4":["12:00","01:00"],"5":["13:00","01:00"],"6":["12:00","00:00"],"7":["12:00","00:00"]}',
  amenities = '{family,parking,generator,outdoor,wifi}', wifi_mbps = 40, price_per_person = 12500,
  food_total = 3920, food_count = 800, service_total = 3680, service_count = 800,
  ambience_total = 3760, ambience_count = 800, value_total = 3440, value_count = 800,
  liked_counts = '{"الأكل":520,"الخدمة":310,"الجلسة":260,"السرعة":190}',
  disliked_counts = '{"الزحمة":140,"الانتظار":60}'
where id = 'grill-karrada';

update public.places set
  hours = '{"1":["10:00","01:00"],"2":["10:00","01:00"],"3":["10:00","01:00"],"4":["10:00","02:00"],"5":["14:00","02:00"],"6":["10:00","01:00"],"7":["10:00","01:00"]}',
  amenities = '{wifi,outdoor,screen,shisha,outlets}', wifi_mbps = 30, price_per_person = 9000,
  food_total = 2250, food_count = 500, service_total = 2350, service_count = 500,
  ambience_total = 2450, ambience_count = 500, value_total = 2100, value_count = 500,
  liked_counts = '{"الإطلالة":410,"الهدوء":230,"القهوة":200}',
  disliked_counts = '{"الأسعار":70,"الباركينگ":40}'
where id = 'tigris-cafe';

update public.places set
  hours = '{"1":["11:00","23:00"],"2":["11:00","23:00"],"3":["11:00","23:00"],"4":["11:00","23:30"],"5":["13:00","23:30"],"6":["11:00","23:00"],"7":["11:00","23:00"]}',
  amenities = '{family,generator,kids}', price_per_person = 10000,
  food_total = 1410, food_count = 300, service_total = 1320, service_count = 300,
  ambience_total = 1260, ambience_count = 300, value_total = 1380, value_count = 300,
  liked_counts = '{"الأكل":220,"الأسعار":140,"السرعة":90}',
  disliked_counts = '{"الزحمة":45}'
where id = 'sham-restaurant';

update public.places set
  hours = '{"1":["18:00","03:00"],"2":["18:00","03:00"],"3":["18:00","03:00"],"4":["18:00","04:00"],"5":["18:00","04:00"],"6":["18:00","03:00"],"7":["18:00","03:00"]}',
  amenities = '{outdoor,shisha,screen,generator,parking}', price_per_person = 30000,
  food_total = 630, food_count = 150, service_total = 645, service_count = 150,
  ambience_total = 720, ambience_count = 150, value_total = 570, value_count = 150,
  liked_counts = '{"الجلسة":120,"الموسيقى":80,"الإطلالة":70}',
  disliked_counts = '{"الأسعار":60,"الصوت العالي":25}'
where id = 'rooftop-zayouna';

update public.places set
  hours = '{"1":["08:00","00:00"],"2":["08:00","00:00"],"3":["08:00","00:00"],"4":["08:00","00:00"],"5":["14:00","00:00"],"6":["08:00","00:00"],"7":["08:00","00:00"]}',
  amenities = '{wifi,outlets,generator,prayer}', wifi_mbps = 50, price_per_person = 6000,
  food_total = 1025, food_count = 250, service_total = 1125, service_count = 250,
  ambience_total = 1150, ambience_count = 250, value_total = 1200, value_count = 250,
  liked_counts = '{"الهدوء":180,"الأسعار":150,"القهوة":95}',
  disliked_counts = '{"الزحمة":30}'
where id = 'study-cafe-arasat';

update public.places set
  hours = '{"1":["14:00","02:00"],"2":["14:00","02:00"],"3":["14:00","02:00"],"4":["14:00","03:00"],"5":["12:00","03:00"],"6":["14:00","02:00"],"7":["14:00","02:00"]}',
  amenities = '{family,parking,kids,generator}', price_per_person = 15000,
  service_total = 920, service_count = 200, ambience_total = 960, ambience_count = 200,
  value_total = 860, value_count = 200,
  liked_counts = '{"الخدمة":90,"النظافة":70,"الأسعار":40}',
  disliked_counts = '{"الزحمة":35,"الانتظار":20}'
where id = 'escape-mansour';

insert into public.menu_items (place_id, section, name, description, price, popular, position) values
  ('grill-karrada', 'المشويات', 'تكة دجاج', 'ويا خبز تنور وسلطة', 9000, true, 1),
  ('grill-karrada', 'المشويات', 'كباب عراقي', 'لحم غنم على الفحم', 10000, true, 2),
  ('grill-karrada', 'المشويات', 'مشويات مشكلة لشخصين', 'كباب، تكة، معلاق', 28000, true, 3),
  ('grill-karrada', 'المشويات', 'معلاق', null, 11000, false, 4),
  ('grill-karrada', 'المقبلات', 'حمص', null, 4000, false, 5),
  ('grill-karrada', 'المقبلات', 'سلطة عربية', null, 3500, false, 6),
  ('grill-karrada', 'المشروبات', 'لبن', null, 1000, false, 7),
  ('grill-karrada', 'المشروبات', 'شاي', null, 500, false, 8),

  ('sham-restaurant', 'الأكل', 'شاورما دجاج عربي', 'ويا ثوم ومخلل', 6000, true, 1),
  ('sham-restaurant', 'الأكل', 'مشاوي مشكلة', 'لشخصين', 22000, true, 2),
  ('sham-restaurant', 'الأكل', 'فلافل', null, 3000, false, 3),
  ('sham-restaurant', 'المقبلات', 'فتوش', null, 4000, true, 4),
  ('sham-restaurant', 'المقبلات', 'حمص بيروتي', null, 4500, false, 5),
  ('sham-restaurant', 'المشروبات', 'ليمون بالنعناع', null, 3000, false, 6),

  ('rooftop-zayouna', 'الأكل', 'برگر السطح', 'لحم بقر، جبن، صوص البيت', 14000, true, 1),
  ('rooftop-zayouna', 'الأكل', 'ستيك', 'ويا خضار مشوية', 32000, false, 2),
  ('rooftop-zayouna', 'الأكل', 'باستا ألفريدو', null, 13000, false, 3),
  ('rooftop-zayouna', 'الأكل', 'سلطة سيزر', null, 9000, false, 4),
  ('rooftop-zayouna', 'السهرة', 'أرگيلة', 'نكهات مختلفة', 10000, true, 5),
  ('rooftop-zayouna', 'المشروبات', 'ليموناضة', null, 5000, false, 6),

  ('tigris-cafe', 'القهوة', 'سبانش لاتيه', null, 6000, true, 1),
  ('tigris-cafe', 'القهوة', 'إسبريسو', null, 3500, false, 2),
  ('tigris-cafe', 'الحلويات', 'تشيزكيك', null, 6500, true, 3),
  ('tigris-cafe', 'الحلويات', 'كرواسون', null, 4000, false, 4),
  ('tigris-cafe', 'المشروبات', 'عصير برتقال', 'طازة', 4500, false, 5),
  ('tigris-cafe', 'السهرة', 'أرگيلة', null, 9000, false, 6),

  ('study-cafe-arasat', 'القهوة', 'أمريكانو', null, 4000, true, 1),
  ('study-cafe-arasat', 'القهوة', 'كابتشينو', null, 4500, false, 2),
  ('study-cafe-arasat', 'الشاي', 'شاي كرك', null, 2500, true, 3),
  ('study-cafe-arasat', 'الأكل', 'ساندويچ حلومي', null, 5000, false, 4),
  ('study-cafe-arasat', 'الحلويات', 'كيكة شوكولاتة', null, 4000, false, 5),

  ('escape-mansour', 'الألعاب', 'بلايستيشن', 'ساعة وحدة', 8000, true, 1),
  ('escape-mansour', 'الألعاب', 'بلياردو', 'ساعة وحدة', 10000, false, 2),
  ('escape-mansour', 'الألعاب', 'نظارات VR', 'جولة 20 دقيقة', 12000, false, 3),
  ('escape-mansour', 'الباقات', 'باقة عائلية', '4 أشخاص، ساعتين، مشروبات', 35000, true, 4),
  ('escape-mansour', 'المشروبات', 'مشروبات غازية', null, 1500, false, 5);

insert into public.offers (place_id, title, details, min_points, ends_at) values
  ('tigris-cafe', 'حلو ببلاش ويا أي قهوة', 'قطعة تشيزكيك أو كرواسون', 0, now() + interval '60 days'),
  ('grill-karrada', 'شاي وحلو على المطعم', 'ويا أي وجبة مشويات', 0, now() + interval '60 days'),
  ('escape-mansour', 'ساعة بلايستيشن إضافية', 'من الأحد للأربعاء', 0, now() + interval '60 days'),
  ('rooftop-zayouna', 'خصم 15% على الفاتورة', 'لأعضاء «مستكشف» وفوق، لحد 11 بالليل', 250, now() + interval '60 days');

-- next Saturday 22:00, Thursday 21:30 and Friday 18:00, Baghdad time
insert into public.events (place_id, kind, title, details, starts_at) values
  ('tigris-cafe', 'match', 'الكلاسيكو على شاشة كبيرة', 'احجز طاولتك قبل المباراة بساعة',
   (date_trunc('day', now() at time zone 'Asia/Baghdad')
     + make_interval(days => (6 - extract(isodow from now() at time zone 'Asia/Baghdad')::integer + 7) % 7)
     + time '22:00') at time zone 'Asia/Baghdad'),
  ('rooftop-zayouna', 'music', 'ليلة عود وطرب', 'عزف حي من 9:30',
   (date_trunc('day', now() at time zone 'Asia/Baghdad')
     + make_interval(days => (4 - extract(isodow from now() at time zone 'Asia/Baghdad')::integer + 7) % 7)
     + time '21:30') at time zone 'Asia/Baghdad'),
  ('escape-mansour', 'other', 'بطولة فيفا للشباب', 'سجّل بالمكان، الجوائز للفائزين الثلاثة',
   (date_trunc('day', now() at time zone 'Asia/Baghdad')
     + make_interval(days => (5 - extract(isodow from now() at time zone 'Asia/Baghdad')::integer + 7) % 7)
     + time '18:00') at time zone 'Asia/Baghdad');
