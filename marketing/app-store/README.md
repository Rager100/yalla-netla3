# صفحة «اوتلي | outly» بالـ App Store

## الصور

ست صور بمقاس **1290×2796** (آيفون 6.9 إنج، المقاس اللي تطلبه Apple). ارفعهن بهذا الترتيب:

| # | الملف | العنوان |
|---|---|---|
| 1 | `appstore-1.png` | وين نطلع الليلة؟ |
| 2 | `appstore-2.png` | كلشي عن المكان |
| 3 | `appstore-3.png` | الأسعار قبل لا تطلع |
| 4 | `appstore-4.png` | شنو قريب منك؟ |
| 5 | `appstore-5.png` | اسأل بالعراقي |
| 6 | `appstore-6.png` | قيّم واجمع نقاط |

بـ App Store Connect: التطبيق ← النسخة ← **Previews and Screenshots** ← **iPhone 6.9"**، واسحبهن. Apple تصغّرهن بنفسها للأحجام الأصغر.

الشاشات لقطات حقيقية من التطبيق (1 كانون الثاني 2027) والأماكن والأسعار والتقييم بيها حقيقية. إذا الصور القديمة مرفوعة بـ App Store Connect، بدّلها: چانت بيها تقييم مخترع.

## نص الصفحة

الاسم في المتجر وتحت الأيقونة

اوتلي | outly

العنوان الفرعي

مطاعم وكافيهات وطلعات بغداد

النص الترويجي

وين نطلع اليوم؟ شوف الأماكن القريبة على الخريطة، قارن المنيو والتقييمات، ورتّب طلعتك ويا ربعك.

الوصف

اكتشف بغداد ويا اوتلي. من قهوة قريبة للصبح إلى عشاء ويا الأصدقاء، اختار المكان اللي يناسب وقتك وذوقك.

• حرّك الخريطة وابحث بالمنطقة اللي تعجبك، أو فلتر حسب نوع المكان والمفتوح هسه.
• شوف الصور والمنيو والأسعار وساعات الدوام حسب المعلومات المتوفرة لكل مكان.
• احفظ الأماكن اللي تعجبك وخطّط طلعتك ويا ربعك.
• احجز بالأماكن اللي تدعم الحجز وشارك تجربتك بتقييم وصور بعد الزيارة.

إذا أنت صاحب مكان، تگدر بعد تأكيد صلاحيتك تحدّث الصور والمنيو وأوقات الدوام وتراجع الحجوزات وتمسح أكواد الزبائن.

الكلمات المفتاحية

مطاعم,كافيهات,بغداد,طلعات,منيو,حجز,تقييمات,عروض,كوفي,عراق,restaurants,cafes,baghdad

الفئة المقترحة Food & Drink ثم Travel.

## تجهيز الإصدار

- ارفع مجلدي marketing/support وmarketing/privacy على موقع عام وتحقق من عمل الرابطين قبل استخدامهما.
- اختر Manually release this version واحفظ الإعداد قبل الإرسال.
- يحتاج فريق المراجعة بيانات دخول مخصصة للوظائف المحمية. أدخلها في App Review Information فقط.
- لتفعيل زر Apple بعد إعداد المزوّد واختباره، استخدم `--dart-define=ENABLE_APPLE_SIGN_IN=true` عند البناء.

## App Review Notes

Browse places and use the map without signing in. To test saved places, bookings and reviews, sign in with the review account provided in App Review Information. Account deletion is available under Account → Settings → Delete account. Location access is optional and used to show nearby places. Venue management requires a separate approved venue role.
