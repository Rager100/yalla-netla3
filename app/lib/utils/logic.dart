import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// Points rules. They mirror the `reviews_after_insert` trigger in Supabase,
/// which is the source of truth; these are only for showing previews in the UI.
class Points {
  static const review = 20;
  static const photo = 10;
  static const video = 30;
  static const visit = 20; // an offer code redeemed at the cashier
  static const booking = 20; // the venue marked the guest as arrived
  static const invite = 20; // a friend joined with my code and earned points

  /// Booking a table needs the «مستكشف» level (enforced by the database too).
  static const bookingMin = 250;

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
      Achievement(tr('اكتب أول تقييم'), tr('تفتح لك مستويات التقييم'), Points.review, mine.isNotEmpty),
      Achievement(tr('ارفع أول صورة'), tr('تفتح لك مستويات الصور'), Points.photo, mine.any((r) => r.hasPhoto)),
      Achievement(tr('ارفع أول فيديو'), tr('الفيديو يجيب نقاط أكثر'), Points.video, mine.any((r) => r.hasVideo)),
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

List<Level> get levels => [
  Level(0, tr('عضو'), tr('تجمع نقاط من كل تقييم وصورة وفيديو')),
  Level(250, tr('مستكشف'), tr('خصم 10% بأماكن مختارة')),
  Level(500, tr('خبير طلعات'), tr('خصم 15% وحجز أولوية')),
  Level(1000, tr('سفير Outly'), tr('دعوات لافتتاحات الأماكن الجديدة')),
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

List<Place> filterPlaces(
  List<Place> places, {
  String query = '',
  Mood? mood,
  PlaceCategory? category,
  Set<Amenity> amenities = const {},
  bool openNow = false,
  DateTime? now,
}) {
  final q = normalizeArabic(query);
  final at = now ?? DateTime.now();
  return places.where((p) {
    if (category != null && p.category != category) return false;
    if (mood != null && !p.moods.contains(mood)) return false;
    if (!p.amenities.containsAll(amenities)) return false;
    if (openNow && openStatus(p.hours, at).state != OpenState.open) return false;
    if (q.isNotEmpty) {
      final hay = normalizeArabic(
        [p.name, p.area, p.typeLabel, p.category.label, ...p.tags, for (final a in p.amenities) a.label].join(' '),
      );
      if (!hay.contains(q)) return false;
    }
    return true;
  }).toList();
}

List<String> get _months => [
  tr('كانون الثاني'), tr('شباط'), tr('آذار'), tr('نيسان'), tr('أيار'), tr('حزيران'),
  tr('تموز'), tr('آب'), tr('أيلول'), tr('تشرين الأول'), tr('تشرين الثاني'), tr('كانون الأول'),
];

/// Dart weekday: Monday = 1 … Sunday = 7.
List<String> get _days => [tr('الاثنين'), tr('الثلاثاء'), tr('الأربعاء'), tr('الخميس'), tr('الجمعة'), tr('السبت'), tr('الأحد')];

/// "الجمعة 11 كانون الأول" with Iraqi month names.
String formatDate(DateTime d, {bool withDay = true}) {
  final base = '${d.day} ${_months[d.month - 1]}';
  return withDay ? '${_days[d.weekday - 1]} $base' : base;
}

/// Wall clock for venue reservations. Booking dates have no time zone.
DateTime baghdadNow() => baghdadTime(DateTime.now());

DateTime baghdadTime(DateTime instant) {
  final t = instant.toUtc().add(const Duration(hours: 3));
  return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
}

bool canRequestSlot(Map<int, (String, String)> hours, DateTime day, String slot, DateTime now) {
  final parts = slot.split(':');
  final at = DateTime(day.year, day.month, day.day, int.parse(parts[0]), int.parse(parts[1]));
  return !at.isBefore(now.add(const Duration(minutes: 30))) &&
      openStatus(hours, at).state != OpenState.closed;
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// "كانون الأول 2026"
String formatMonthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

/// What a points-ledger reason means to the user.
/// Shown after a review is saved. A review written again for the same place gives nothing new.
String reviewThanks(int points) =>
    points > 0 ? trf('شكراً! ربحت {0} نقطة', [points]) : tr('شكراً! انحفظ تقييمك');

String pointsReasonLabel(String reason) => switch (reason) {
      'review' => tr('تقييم'),
      'visit' => tr('زيارة بكود عرض'),
      'booking' => isEn ? 'Booking attended' : 'حجز وحضور',
      'invite' => isEn ? 'Friend invited' : 'دعوة صديق',
      _ => reason,
    };

/// "قبل يومين" style relative day.
String relativeDay(DateTime d, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(d)).inDays;
  if (days <= 0) return tr('اليوم');
  if (days == 1) return tr('أمس');
  if (days == 2) return tr('قبل يومين');
  if (days < 7) return trf('قبل {0} أيام', [days]);
  if (days < 14) return tr('قبل أسبوع');
  if (days < 30) return trf('قبل {0} أسابيع', [(days ~/ 7)]);
  return formatDate(d, withDay: false);
}

String countLabel(int n) {
  if (n == 1) return tr('مكان واحد');
  if (n == 2) return tr('مكانين');
  if (n >= 3 && n <= 10) return trf('{0} أماكن', [n]);
  return trf('{0} مكان', [n]);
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
  return '$h12:$m ${h < 12 ? (isEn ? 'AM' : 'ص') : (isEn ? 'PM' : 'م')}';
}

/// 1-based rank of [p] among the reviewed places of its category, best rated
/// first, and how many reviewed places that category has: (rank, total).
/// A place nobody has reviewed yet is not ranked: (0, total).
(int, int) categoryRank(List<Place> all, Place p) {
  final same = all.where((x) => x.category == p.category && x.reviewCount > 0).toList()
    ..sort((a, b) {
      final r = b.rating.compareTo(a.rating);
      return r != 0 ? r : b.reviewCount.compareTo(a.reviewCount);
    });
  if (p.reviewCount == 0) return (0, same.length);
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


// ─────────────────────────────────────────────────────────────── opening hours

enum OpenState { open, closingSoon, closed, unknown }

class OpenStatus {
  const OpenStatus(this.state, this.label);
  final OpenState state;
  final String label;

  bool get isOpen => state == OpenState.open || state == OpenState.closingSoon;
}

int _minutes(String hhmm) {
  final p = hhmm.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

/// "00:00" → "12 بالليل", "14:30" → "2:30 الظهر", "02:00" → "2 بالليل".
String clockWords(String hhmm) {
  final total = _minutes(hhmm) % (24 * 60);
  final h = total ~/ 60;
  final m = total % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  if (isEn) return '$h12${m == 0 ? '' : ':${m.toString().padLeft(2, '0')}'} ${h < 12 ? 'AM' : 'PM'}';
  final part = switch (h) {
    0 || 1 || 2 => tr('بالليل'),
    3 || 4 => tr('الفجر'),
    >= 5 && < 12 => tr('الصبح'),
    >= 12 && < 16 => tr('الظهر'),
    >= 16 && < 20 => tr('المسا'),
    _ => tr('بالليل'),
  };
  return m == 0 ? '$h12 $part' : '$h12:${m.toString().padLeft(2, '0')} $part';
}

/// Open or closed at [now], from weekly hours where a closing time at or
/// before the opening time runs past midnight into the next day.
OpenStatus openStatus(Map<int, (String, String)> hours, DateTime now) {
  if (hours.isEmpty) return const OpenStatus(OpenState.unknown, '');
  final m = now.hour * 60 + now.minute;
  final today = now.weekday;
  final yesterday = today == 1 ? 7 : today - 1;

  OpenStatus openUntil(String close, int minutesLeft) => minutesLeft <= 60
      ? OpenStatus(OpenState.closingSoon, minutesLeft <= 5 ? tr('يسد هسة') : trf('يسد بعد {0} دقيقة', [minutesLeft]))
      : OpenStatus(OpenState.open, trf('مفتوح · يسد {0}', [(clockWords(close))]));

  // Still inside last night's hours?
  final y = hours[yesterday];
  if (y != null) {
    final o = _minutes(y.$1), c = _minutes(y.$2);
    if (c <= o && m < c) return openUntil(y.$2, c - m);
  }
  final t = hours[today];
  if (t != null) {
    final o = _minutes(t.$1), c = _minutes(t.$2);
    final overnight = c <= o;
    if (m >= o && (overnight || m < c)) {
      return openUntil(t.$2, overnight ? (24 * 60 - m) + c : c - m);
    }
    if (m < o) return OpenStatus(OpenState.closed, trf('سادّ · يفتح {0}', [(clockWords(t.$1))]));
  }
  final tomorrow = hours[today == 7 ? 1 : today + 1];
  return OpenStatus(
    OpenState.closed,
    tomorrow == null ? tr('سادّ هسة') : trf('سادّ · يفتح باچر {0}', [(clockWords(tomorrow.$1))]),
  );
}

// ─────────────────────────────────────────────────────────────── money

/// 12500 → "12,500 د.ع"
String formatIqd(int v) => trf('{0} د.ع', [(formatCount(v))]);

/// Rounded to a friendly amount: 12,500 stays, 12,300 → 12,500.
String spendLabel(int perPerson) {
  final rounded = ((perPerson / 500).round() * 500).clamp(500, 100000000);
  return trf('حوالي {0} للشخص', [(formatIqd(rounded))]);
}

// ─────────────────────────────────────────────────────────────── review highlights

/// What reviewers can tick as good or bad, in the order the form shows them.
const likedTags = ['الأكل', 'الخدمة', 'الجلسة', 'الأسعار', 'النظافة', 'السرعة', 'الإطلالة', 'القهوة', 'الموسيقى', 'الهدوء'];
const dislikedTags = ['الزحمة', 'الانتظار', 'الأسعار', 'الصوت العالي', 'النظافة', 'الخدمة', 'الباركينگ'];

/// The [n] most mentioned tags, most mentioned first.
List<String> topTags(Map<String, int> counts, int n) {
  final e = counts.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) {
      final c = b.value.compareTo(a.value);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
  return e.take(n).map((e) => e.key).toList();
}

// ─────────────────────────────────────────────────────────────── ask (offline understanding)

/// What a plain-language request asks for.
class AskQuery {
  AskQuery({this.category, Set<Amenity>? amenities, this.mood, this.area, this.openNow = false, this.cheap = false})
      : amenities = amenities ?? {};

  PlaceCategory? category;
  final Set<Amenity> amenities;
  Mood? mood;
  String? area;
  bool openNow;
  bool cheap;

  bool get isEmpty => category == null && amenities.isEmpty && mood == null && area == null && !openNow && !cheap;
}

bool _hasAny(String text, List<String> words) => words.any((w) => text.contains(normalizeArabic(w)));

/// Understands requests like "اريد كافيه هادي بالمنصور بيه واي فاي ومفتوح هسة".
AskQuery parseAsk(String text, Iterable<String> areas) {
  final t = normalizeArabic(text.toLowerCase());
  final q = AskQuery();
  if (_hasAny(t, ['كافيه', 'كوفي', 'قهوه', 'قهوة', 'كافي', 'cafe', 'café', 'coffee'])) {
    q.category = PlaceCategory.cafe;
  } else if (_hasAny(t, ['مطعم', 'اكل', 'عشا', 'غدا', 'فطور', 'مشويات', 'شاورما', 'جوعان', 'مندي', 'كباب', 'برگر', 'برجر', 'بيتزا', 'سمك', 'مسگوف', 'restaurant', 'food', 'dinner', 'lunch', 'breakfast', 'eat', 'hungry', 'burger', 'pizza', 'grill'])) {
    q.category = PlaceCategory.restaurant;
  } else if (_hasAny(t, ['العاب', 'لعب', 'ترفيه', 'بلايستيشن', 'بليارد', 'سينما', 'مول', 'game', 'games', 'fun', 'cinema', 'mall', 'billiard', 'bowling'])) {
    q.category = PlaceCategory.entertainment;
  }
  const amenityWords = {
    Amenity.wifi: ['واي فاي', 'وايفاي', 'انترنت', 'wifi', 'wi-fi', 'internet'],
    Amenity.generator: ['مولده', 'كهرباء', 'generator', 'power'],
    Amenity.parking: ['باركينگ', 'باركنك', 'موقف', 'وقوف السياره', 'parking'],
    Amenity.family: ['عوائل', 'عائله', 'عائلي', 'اهلي', 'العائله', 'family', 'families'],
    Amenity.outdoor: ['برا', 'خارجي', 'خارجيه', 'سطح', 'outdoor', 'terrace', 'rooftop', 'garden'],
    Amenity.shisha: ['اركيله', 'ارگيله', 'نركيله', 'شيشه', 'shisha', 'hookah', 'argileh'],
    Amenity.outlets: ['شاحن', 'شحن', 'شواحن', 'charger', 'charging', 'outlet'],
    Amenity.screen: ['مباراه', 'ماتش', 'كوره', 'الكلاسيكو', 'شاشه', 'match', 'football', 'screen'],
    Amenity.kids: ['اطفال', 'جهال', 'صغار', 'kids', 'children'],
    Amenity.prayer: ['صلاه', 'مصلى', 'prayer'],
  };
  amenityWords.forEach((a, words) {
    if (_hasAny(t, words)) q.amenities.add(a);
  });
  if (_hasAny(t, ['هادي', 'هادئ', 'ادرس', 'دراسه', 'شغل', 'اشتغل', 'quiet', 'study', 'work', 'laptop'])) {
    q.mood = Mood.work;
  } else if (_hasAny(t, ['رومانسي', 'خطيبتي', 'زوجتي', 'مرتي', 'حبيبتي', 'romantic', 'date', 'wife', 'girlfriend'])) {
    q.mood = Mood.romantic;
  } else if (_hasAny(t, ['سهره', 'نسهر', 'night out', 'late night'])) {
    q.mood = Mood.night;
  } else if (_hasAny(t, ['ربع', 'شباب', 'اصدقائي', 'اصدقاء', 'friends', 'group'])) {
    q.mood = Mood.youth;
  } else if (q.amenities.contains(Amenity.family)) {
    q.mood = Mood.family;
  }
  for (final a in areas) {
    final n = normalizeArabic(a);
    // "عرصات الهندية" also matches "بالعرصات"
    final parts = n.replaceAll('ال', '').split(' ').where((w) => w.length >= 4);
    if (n.isNotEmpty && (t.contains(n) || parts.any(t.contains))) {
      q.area = a;
      break;
    }
  }
  q.openNow = _hasAny(t, ['مفتوح', 'هسه', 'الحين', 'الليله', 'لحد', 'open now', 'open', 'tonight', 'right now']);
  q.cheap = _hasAny(t, ['رخيص', 'ميزانيه', 'مو غالي', 'اقتصادي', 'على قد', 'cheap', 'budget', 'affordable']);
  return q;
}

/// Places that fit [q], best first. Drops the softest wishes when nothing
/// matches, and says so in [relaxed].
({List<Place> places, bool relaxed}) answerAsk(List<Place> all, AskQuery q, DateTime now) {
  List<Place> run({required bool strictMood, required bool strictAmenities, required bool strictOpen}) {
    final out = all.where((p) {
      if (q.category != null && p.category != q.category) return false;
      if (q.area != null && p.area != q.area) return false;
      if (strictMood && q.mood != null && !p.moods.contains(q.mood)) return false;
      if (strictAmenities && !p.amenities.containsAll(q.amenities)) return false;
      if (strictOpen && q.openNow && !openStatus(p.hours, now).isOpen) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        if (q.cheap) {
          final c = (a.pricePerPerson ?? 1 << 30).compareTo(b.pricePerPerson ?? 1 << 30);
          if (c != 0) return c;
        }
        final score = b.amenities.intersection(q.amenities).length.compareTo(a.amenities.intersection(q.amenities).length);
        return score != 0 ? score : b.rating.compareTo(a.rating);
      });
    return out;
  }

  final strict = run(strictMood: true, strictAmenities: true, strictOpen: true);
  if (strict.isNotEmpty) return (places: strict.take(3).toList(), relaxed: false);
  final loose = run(strictMood: false, strictAmenities: false, strictOpen: true);
  if (loose.isNotEmpty) return (places: loose.take(3).toList(), relaxed: true);
  return (places: run(strictMood: false, strictAmenities: false, strictOpen: false).take(3).toList(), relaxed: true);
}

/// The offer code inside whatever a QR held: the app link
/// (yallanetla3://app/redeem/AB12CD), a web link ending in /redeem/AB12CD, or
/// the bare code. Null when it is not one of ours.
String? parseRedeemCode(String? raw) {
  if (raw == null) return null;
  final t = raw.trim();
  final m = RegExp(r'/redeem/([A-Za-z0-9]{4,10})/?$').firstMatch(t) ?? RegExp(r'^([A-Za-z0-9]{4,10})$').firstMatch(t);
  return m?.group(1)?.toUpperCase();
}


/// Words that carry no meaning for a place search.
const _askStopWords = {
  'اريد', 'ابي', 'ابغي', 'اكو', 'وين', 'شنو', 'بيه', 'بيها', 'مكان', 'اماكن', 'احسن', 'اطيب', 'يمكن', 'لو', 'من', 'على',
  'الى', 'هذا', 'هاي', 'كلش', 'زين', 'حلو', 'want', 'where', 'what', 'place', 'places', 'best', 'good', 'with', 'the',
  'and', 'for', 'near', 'some', 'any', 'baghdad', 'بغداد',
};

/// Places whose name, type, highlights, area or services contain the words of
/// [text] (Arabic or English), most matching words first, then by rating.
List<Place> textMatches(List<Place> all, String text) {
  final words = normalizeArabic(text.toLowerCase())
      .split(RegExp(r'[\s،,.?!؟]+'))
      .map((w) => w.startsWith('بال') && w.length > 5 ? w.substring(3) : w)
      .map((w) => w.startsWith('ال') && w.length > 4 ? w.substring(2) : w)
      .where((w) => w.length >= 3 && !_askStopWords.contains(w))
      .toSet();
  if (words.isEmpty) return [];
  final scored = <(Place, int)>[];
  for (final p in all) {
    final hay = normalizeArabic([
      p.name, p.typeLabel, p.area, ...p.tags, p.category.label, p.category.singular, p.category.name,
      for (final a in p.amenities) ...[a.label, a.name],
      for (final m in p.moods) ...[m.label, m.name],
    ].join(' ').toLowerCase());
    final n = words.where(hay.contains).length;
    if (n > 0) scored.add((p, n));
  }
  scored.sort((a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : b.$1.rating.compareTo(a.$1.rating));
  return [for (final s in scored) s.$1];
}

/// The same kind of place, in the words people use for it.
const _kinds = [
  ['سينما', 'cinema', 'movie', 'movies'],
  ['بادل', 'padel'],
  ['مول', 'مولات', 'mall', 'malls'],
  ['جيم', 'رياضي', 'gym', 'fitness'],
  ['مندي', 'mandi'],
  ['شاورما', 'shawarma'],
  ['مشويات', 'كباب', 'grill', 'kebab'],
  ['بيتزا', 'pizza'],
  ['برگر', 'برجر', 'burger', 'burgers'],
  ['فلافل', 'falafel'],
  ['ستيك', 'steak'],
  ['صيدلية', 'pharmacy'],
  ['حلاقة', 'صالون', 'حلاق', 'barber', 'salon'],
];

Set<String> _words(String s) => {
      for (final w in normalizeArabic(s).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
        if (w.isNotEmpty) ...[
          w,
          for (final pre in ['بال', 'لل', 'ال', 'ب'])
            if (w.startsWith(pre) && w.length > pre.length + 2) w.substring(pre.length),
        ],
    };

/// Places of the exact kind [text] names («سينما», "padel"), or none when it
/// names no kind we list. A cinema question must not end in a gym.
List<Place> kindMatches(List<Place> all, String text) {
  final asked = _words(text);
  final wanted = {
    for (final kind in _kinds)
      if (kind.map(normalizeArabic).any(asked.contains)) ...kind.map(normalizeArabic),
  };
  if (wanted.isEmpty) return [];
  return all.where((p) => _words([p.name, p.typeLabel, ...p.tags].join(' ')).any(wanted.contains)).toList();
}

/// A sensible suggestion when a question names nothing we understand:
/// the best-rated places that are open right now (or the best overall).
List<Place> topPicks(List<Place> all, DateTime now, {int count = 3}) {
  final byRating = [...all]..sort((a, b) => b.rating.compareTo(a.rating));
  final open = byRating.where((p) => openStatus(p.hours, now).isOpen).toList();
  return (open.isNotEmpty ? open : byRating).take(count).toList();
}
