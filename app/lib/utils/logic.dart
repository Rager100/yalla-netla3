import 'package:yalla_netla3/models/models.dart';

/// Points rules. They mirror the `reviews_after_insert` trigger in Supabase,
/// which is the source of truth; these are only for showing previews in the UI.
class Points {
  static const review = 20;
  static const photo = 10;
  static const video = 30;

  static int forReview({bool photo = false, bool video = false}) =>
      review + (photo ? Points.photo : 0) + (video ? Points.video : 0);
}

class Achievement {
  const Achievement(this.title, this.sub, this.points, this.done);
  final String title;
  final String sub;
  final int points;
  final bool done;
}

List<Achievement> achievements(List<Review> mine) => [
      Achievement('اكتب أول تقييم', 'تفتح لك مستويات التقييم', Points.review, mine.isNotEmpty),
      Achievement('ارفع أول صورة', 'تفتح لك مستويات الصور', Points.photo, mine.any((r) => r.hasPhoto)),
      Achievement('ارفع أول فيديو', 'الفيديو يجيب نقاط أكثر', Points.video, mine.any((r) => r.hasVideo)),
    ];

const monthlyGoal = 5;

/// Distinct places the user reviewed in [now]'s month.
int monthlyProgress(List<Review> mine, DateTime now) => mine
    .where((r) => r.createdAt.year == now.year && r.createdAt.month == now.month)
    .map((r) => r.placeId)
    .toSet()
    .length;

class Level {
  const Level(this.min, this.title, this.perk);
  final int min;
  final String title;
  final String perk;
}

const levels = [
  Level(0, 'عضو', 'تجمع نقاط من كل تقييم وصورة وفيديو'),
  Level(250, 'مستكشف', 'خصم 10% بأماكن مختارة'),
  Level(500, 'خبير طلعات', 'خصم 15% وحجز أولوية'),
  Level(1000, 'سفير يلا نطلع', 'دعوات لافتتاحات الأماكن الجديدة'),
];

Level levelFor(int points) => levels.lastWhere((l) => points >= l.min);

Level? nextLevel(int points) {
  for (final l in levels) {
    if (l.min > points) return l;
  }
  return null;
}

/// Arabic-aware normalisation: أ/إ/آ→ا, ة→ه, ى→ي, strip diacritics and tatweel.
String normalizeArabic(String s) => s
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[ً-ٟـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

List<Place> filterPlaces(List<Place> places, {String query = '', Mood? mood, PlaceCategory? category}) {
  final q = normalizeArabic(query);
  return places.where((p) {
    if (category != null && p.category != category) return false;
    if (mood != null && !p.moods.contains(mood)) return false;
    if (q.isNotEmpty) {
      final hay = normalizeArabic([p.name, p.area, p.typeLabel, p.category.label, ...p.tags].join(' '));
      if (!hay.contains(q)) return false;
    }
    return true;
  }).toList();
}

const _months = [
  'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
  'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
];

/// Dart weekday: Monday = 1 … Sunday = 7.
const _days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// "الجمعة 11 كانون الأول" with Iraqi month names.
String formatDate(DateTime d, {bool withDay = true}) {
  final base = '${d.day} ${_months[d.month - 1]}';
  return withDay ? '${_days[d.weekday - 1]} $base' : base;
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// "قبل يومين" style relative day.
String relativeDay(DateTime d, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(d)).inDays;
  if (days <= 0) return 'اليوم';
  if (days == 1) return 'أمس';
  if (days == 2) return 'قبل يومين';
  if (days < 7) return 'قبل $days أيام';
  if (days < 14) return 'قبل أسبوع';
  if (days < 30) return 'قبل ${days ~/ 7} أسابيع';
  return formatDate(d, withDay: false);
}

String countLabel(int n) {
  if (n == 1) return 'مكان واحد';
  if (n == 2) return 'مكانين';
  if (n >= 3 && n <= 10) return '$n أماكن';
  return '$n مكان';
}

/// 1240 → "1,240"
String formatCount(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// Postgres date literal (yyyy-mm-dd) for a local date.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "+20" that keeps its sign in front inside right-to-left text.
String plusPoints(int n) => '\u2066+$n\u2069';

/// "الجمعة" for a date.
String weekdayName(DateTime d) => _days[d.weekday - 1];

/// "20:30" → "8:30 م", "09:00" → "9:00 ص".
String formatTime12(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length < 2) return hhmm;
  final h = int.tryParse(parts[0]);
  final m = parts[1].padLeft(2, '0').substring(0, 2);
  if (h == null) return hhmm;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:$m ${h < 12 ? 'ص' : 'م'}';
}

/// 1-based rank of [p] among places of the same category, best rated first,
/// and how many places that category has: (rank, total).
(int, int) categoryRank(List<Place> all, Place p) {
  final same = all.where((x) => x.category == p.category).toList()
    ..sort((a, b) {
      final r = b.rating.compareTo(a.rating);
      return r != 0 ? r : b.reviewCount.compareTo(a.reviewCount);
    });
  final i = same.indexWhere((x) => x.id == p.id);
  return (i < 0 ? same.length + 1 : i + 1, same.length);
}

/// Unsplash photos are resized by their CDN; other URLs are returned unchanged.
String sizedPhoto(String url, double logicalWidth, double devicePixelRatio) {
  if (!url.contains('images.unsplash.com')) return url;
  final px = logicalWidth * devicePixelRatio;
  // Bucket the size so one picture is not downloaded at many widths.
  final w = px <= 400 ? 400 : (px <= 800 ? 800 : 1200);
  return '$url${url.contains('?') ? '&' : '?'}w=$w&q=75&auto=format&fit=crop';
}
