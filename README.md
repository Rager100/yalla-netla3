# يلا نطلع 🟢

تطبيق موبايل يساعدك تلگى وين تطلع ببغداد: مطاعم، كافيهات وأماكن ترفيه — خريطة، تخطيط طلعات، تقييمات بالصور والفيديو، حجز طاولات، نقاط ومكافآت، ولوحة تحكم للمطاعم.

| المجلد | شنو بيه |
|---|---|
| [`app/`](app/) | **تطبيق Flutter** (Android / iOS / Web) مربوط بـ Supabase — هذا التطبيق الأساسي. الهيكل والمهام بـ [`app/TODO.md`](app/TODO.md) |
| [`supabase/`](supabase/) | قاعدة البيانات: الجداول، الصلاحيات (RLS)، نظام النقاط، التخزين والبيانات الأولية |
| [`web/`](web/) | النسخة الأولى (React) — نموذج أولي يشتغل بدون سيرفر |
| [`design/`](design/) | ملفات الموك اب الأصلية |

## تشغيل التطبيق (Flutter)

تحتاج [Flutter](https://docs.flutter.dev/get-started/install) 3.27 أو أحدث.

```bash
cd app
```
```bash
flutter create . --platforms=android,ios,web --project-name yalla_netla3 --org app.yallanetla3
```
```bash
rm test/widget_test.dart
```
```bash
flutter pub get
```
```bash
flutter run
```

الأمر `flutter create .` يسوي مجلدات المنصات (android / ios / web) مرة وحدة فقط وما يمسح الكود الموجود. بعده:

- **Android:** ضيف هذا السطر بـ `android/app/src/main/AndroidManifest.xml` فوق `<application`، حتى نسخة الـ release تگدر توصل للإنترنت:
  `<uses-permission android:name="android.permission.INTERNET"/>`
- **iOS:** ضيف لـ `ios/Runner/Info.plist` المفتاحين `NSPhotoLibraryUsageDescription` و `NSCameraUsageDescription` (لرفع صور وفيديو التقييمات).

التطبيق مربوط تلقائياً بمشروع Supabase مالتنا. لربطه بمشروع ثاني:

```bash
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_xxx
```

### الاختبارات

```bash
flutter analyze && flutter test
```

كل push على GitHub يشغّل الفحص والاختبارات ويبني **APK** تنزله من صفحة الـ Actions (artifact اسمه `yalla-netla3-apk`).

## رفع نسخة iOS على TestFlight

أكو workflow جاهز (`.github/workflows/testflight.yml`) يبني التطبيق على Mac بـ GitHub ويرفعه لـ TestFlight. تحتاج تسوي هالشي مرة وحدة:

1. **حساب Apple Developer** مدفوع (99$ بالسنة) — developer.apple.com.
2. **سجّل التطبيق بـ App Store Connect:** Apps ← + ← New App، واختار Bundle ID (مثلاً `app.yallanetla3.ios`). إذا ما موجود بالقائمة سجّله أول من developer.apple.com ← Identifiers.
3. **سوّي مفتاح API:** App Store Connect ← Users and Access ← Integrations ← App Store Connect API ← + بصلاحية **Admin**. نزّل ملف `AuthKey_XXXX.p8` (ينزل مرة وحدة بس) وسجّل الـ Key ID والـ Issuer ID.
4. **بـ GitHub:** Settings ← Secrets and variables ← Actions:
   - Secrets: `APPLE_TEAM_ID`، `APP_STORE_CONNECT_KEY_ID`، `APP_STORE_CONNECT_ISSUER_ID`، `APP_STORE_CONNECT_KEY` (الصق محتوى ملف الـ .p8 كامل)
   - Variables: `IOS_BUNDLE_ID` (نفس اللي بالخطوة 2)
5. **شغّله:** تبويب Actions ← TestFlight ← Run workflow. بعد ما يخلص بـ 15–30 دقيقة تقريباً، Apple تعالج النسخة وتظهر بـ TestFlight.

### خريطة گوگل

الخريطة تشتغل بگوگل لما ينضاف المفتاح، وبدونه تبقى على OpenStreetMap:

1. افتح [Google Cloud Console](https://console.cloud.google.com)، سوّي مشروع، وفعّل الدفع (Billing). گوگل تطلب بطاقة.
2. من APIs & Services ← Library فعّل **Map Tiles API**.
3. من Credentials ← Create credentials ← API key. بعدين قيّد المفتاح: Application restrictions ← iOS apps ← معرّف التطبيق (نفس `BUNDLE_ID`)، و API restrictions ← Map Tiles API بس.
4. من صفحة Map Tiles API ← Quotas حدد طلبات خرائط 2D بـ 3,200 باليوم، حتى تبقى ضمن المجاني (100,000 مربع بالشهر).
5. بـ GitHub ← Settings ← Secrets and variables ← Actions، ضيف Secret باسم `GOOGLE_MAPS_KEY`. لا تحط المفتاح بالكود ولا بالمحادثات.
6. شغّل TestFlight من جديد.

كل تشغيل ياخذ رقم build جديد تلقائياً.

## الشاشات

| الشاشة | شنو بيها |
|---|---|
| استكشف | بحث يفهم العربي (أ/ا، ة/ه، ى/ي)، فلترة حسب الجو، الأماكن المميزة، رصيد النقاط |
| الخريطة | دبابيس حسب النوع، فلترة (مطاعم / كافيهات / ترفيه / المحفوظات) |
| صفحة المكان | مفضلة، اتصال، واتساب، خرائط Google، حجز طاولة، آراء الزباين مع الصور والفيديو |
| طلعاتي | طلعات بعدة أماكن بالترتيب، المفضلة، قوائم محفوظة، تقييم الطلعات المنتهية |
| قيّم | تقييم مع صورة/فيديو، إنجازات، تحدي الشهر |
| حسابي | محفظة النقاط وسجلها، مستويات الأعضاء، حجوزاتي، الإشعارات، تعديل الاسم، تسجيل خروج |
| إدارة تطبيق أوتلي | إضافة الأماكن وتعديل معلومات الدليل وربط الحسابات والبلاغات وإحصائيات عامة |
| إدارة مشروعي | حجوزات المكان وصوره ودوامه ومنيوه وعروضه وفعالياته والردود والإحصائيات |
| لوحة الموظف | حجوزات المكان ومسح أكواد الزبائن |
| دخول / حساب جديد | بالإيميل والرمز |

## قاعدة البيانات (Supabase)

المشروع: `yalla-netla3` · المنطقة: فرانكفورت (eu-central-1) · الرابط: `https://ntsofsyskrftlmqruyrh.supabase.co`

**الجداول:** `profiles`, `places`, `place_members`, `reviews`, `points_ledger`, `favorites`, `saved_lists`, `saved_list_places`, `trips`, `trip_stops`, `bookings` + مخزن الملفات `review-media`.

**الحماية:** كل الجداول عليها Row Level Security:
- كل واحد يشوف ويعدّل بس بياناته (طلعات، مفضلة، حجوزات).
- النقاط والتقييم العام للمكان تنحسب داخل قاعدة البيانات بـ triggers — المستخدم ما يگدر يغيرها.
- تقييم واحد لكل شخص لكل مكان.
- الزبون يگدر بس يلغي حجزه؛ صاحب المكان أو موظفه يأكد أو يلغي.
- الزوار بدون حساب يشوفون الأماكن والتقييمات بس.

**ربط حساب بمكان**

1. من حسابي ← إدارة تطبيق أوتلي، اختار المكان من الدليل أو اضغط «إضافة مكان».
2. للحساب الموجود اختار «ربط حساب موجود»، دوّر بالإيميل وحدد مالك أو موظف. للحساب الجديد اختار «إنشاء حساب صاحب مشروع» وخلّي صاحب المشروع يكمل التفعيل من بريده.
3. بعد الربط يسحب صاحب الحساب صفحة حسابي للتحديث. إذا مرتبط بأكثر من مكان يبدّل بينها داخل لوحة المشروع.
4. الحجز عبر التطبيق يحتاج مكان حقيقي ونشط وفريق مرتبط بحساب مفعّل، ورصيد الزبون 250 نقطة على الأقل. عند غياب الفريق تبقى خيارات الاتصال والاتجاهات حسب بيانات المكان.

صلاحية إدارة التطبيق وحدها ما تتيح بيانات الضيوف أو مسح الأكواد. إذا نفس الشخص يدير مشروع همّين، اربط حسابه بشكل صريح بالمكان حتى تظهر اللوحتان بشكل منفصل.

## المساعد الذكي «اسأل يلا نطلع»

دالة على Supabase (`supabase/functions/ask`) تاخذ سؤال الزبون، وتجيب الأماكن والفعاليات من قاعدة البيانات، وتحسب منو مفتوح هسة بتوقيت بغداد، وبعدين تسأل Claude يختار الأنسب ويكتب رد قصير بالعراقي.

- **حتى يشتغل:** سوّي مفتاح API من Claude Console، وحطه بـ Supabase ← Edge Functions ← Secrets باسم `ANTHROPIC_API_KEY`. لا تحطه بالكود ولا بالمحادثات.
- **الموديل:** `claude-opus-5-5` افتراضياً. تگدر تبدله بـ Secret اسمه `ASK_MODEL` (مثلاً `claude-haiku-5-5` أرخص بهواية).
- **الحماية:** بس المسجّلين يسألون، و30 سؤال باليوم لكل مستخدم (`ASK_DAILY_LIMIT`).
- **إذا ماكو مفتاح أو صار خطأ:** التطبيق يجاوب ببحث داخلي بدون إنترنت.

## شكل الآيفون (Liquid Glass)

على iOS 26 وما بعده التطبيق يستخدم عناصر Apple نفسها عن طريق حزمة `cupertino_native_better`:
شريط التبويب الزجاجي الطايف، أزرار الرجوع والإغلاق والقلب الزجاجية، أيقونات SF Symbols بالقوائم،
المفاتيح ونوافذ التأكيد. الشريط العلوي شفاف والمحتوى يتلاشى تحته مثل تطبيقات Apple.
على الآيفون الأقدم وعلى الأندرويد والمتصفح يطلع البديل العادي (Cupertino).
التطبيق يحتاج iOS 15 أو أحدث (`setup_ios.sh` يضبطها).

جولة على كل صفحات حسابي بمحاكي الآيفون ويا صور لكل صفحة: `integration_test/account_tour_test.dart` (الطريقة مكتوبة بأول الملف).

## الوضع الليلي

التطبيق يتبع وضع التلفون تلقائياً، وتگدر تختار «فاتح» أو «داكن» من حسابي ← المظهر. كل الألوان بمكان واحد: `app/lib/theme/yalla_theme.dart`.

## نظام النقاط
- تقييم **+20** · صورة **+10** · فيديو **+30**
- المستويات: عضو (0) ← مستكشف (250) ← خبير طلعات (500) ← سفير يلا نطلع (1000)

## لازم تعرفها
- أرقام الهواتف والواتساب وإيميل الدعم بالبيانات الأولية **وهمية** — بدّلها بالحقيقية.
- تأكيد الإيميل مفعّل بـ Supabase بشكل افتراضي: المستخدم الجديد يوصله رابط تأكيد قبل أول دخول. تگدر تطفيه من Authentication ← Providers ← Email.
- الخريطة حالياً رسم توضيحي؛ الإحداثيات الحقيقية (lat/lng) محفوظة بالجدول للخطوة الجاية.

## الخطوات الجاية
- [ ] خريطة حقيقية (flutter_map أو Google Maps) بالإحداثيات المحفوظة
- [ ] صور حقيقية للأماكن (`cover_url`)
- [ ] إشعارات (Firebase Cloud Messaging) لتأكيد الحجز
- [ ] دخول برقم الهاتف (OTP) — يحتاج مزوّد SMS
- [ ] صفحة المنيو
- [ ] نشر على Google Play و App Store
