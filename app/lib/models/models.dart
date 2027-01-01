import 'package:flutter/material.dart';

import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/l10n/tr.dart';

enum PlaceCategory {
  restaurant('مطاعم', 'مطعم'),
  cafe('كافيهات', 'كافيه'),
  entertainment('ترفيه', 'مكان ترفيه'),
  // Named exactly like the value in the database.
  // ignore: constant_identifier_names
  health_beauty('صحة وجمال', 'صحة وجمال');

  const PlaceCategory(this._label, this._singular);

  /// Plural label, used for filters and section titles ("مطاعم").
  final String _label;
  String get label => tr(_label);
  final String _singular;
  String get singular => tr(_singular);

  static PlaceCategory parse(String v) =>
      PlaceCategory.values.firstWhere((c) => c.name == v, orElse: () => PlaceCategory.entertainment);

  /// Line icons that sit well next to AppIcons.
  IconData get icon => switch (this) {
        PlaceCategory.restaurant => Icons.restaurant_outlined,
        PlaceCategory.cafe => Icons.local_cafe_outlined,
        PlaceCategory.entertainment => AppIcons.gamecontroller,
        PlaceCategory.health_beauty => Icons.spa_outlined,
      };
}

/// Services a place offers, stored by name in `places.amenities`.
enum Amenity {
  wifi('واي فاي', AppIcons.wifi),
  generator('مولدة', AppIcons.bolt_fill),
  parking('باركينگ', AppIcons.car_fill),
  family('عوائل', AppIcons.person_3_fill),
  outdoor('جلسات خارجية', AppIcons.tree),
  shisha('أرگيلة', AppIcons.flame),
  outlets('شواحن', AppIcons.battery_charging),
  screen('شاشة مباريات', AppIcons.tv),
  kids('ألعاب أطفال', AppIcons.smiley),
  prayer('مكان صلاة', AppIcons.moon_stars);

  const Amenity(this._label, this.icon);
  final String _label;
  String get label => tr(_label);
  final IconData icon;

  static Amenity? tryParse(String v) {
    for (final a in Amenity.values) {
      if (a.name == v) return a;
    }
    return null;
  }
}

enum Mood {
  family('عائلي', 'العائلات'),
  youth('شباب', 'الشباب'),
  romantic('رومانسي', 'الأزواج'),
  work('شغل', 'الشغل والدراسة'),
  night('سهرة', 'السهرات');

  const Mood(this._label, this._audience);
  final String _label;
  String get label => tr(_label);

  /// Who or what the place suits: "يناسب العائلات".
  final String _audience;
  String get audience => tr(_audience);

  static Mood? tryParse(String v) {
    for (final m in Mood.values) {
      if (m.name == v) return m;
    }
    return null;
  }
}

Color parseHexColor(String? hex, [Color fallback = const Color(0xFF333333)]) {
  if (hex == null || hex.length != 7 || !hex.startsWith('#')) return fallback;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

DateTime _date(dynamic v) => DateTime.parse(v as String);

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.area,
    required this.category,
    required this.typeLabel,
    required this.priceLevel,
    required this.rating,
    required this.reviewCount,
    required this.color,
    this.openUntil,
    this.coverUrl,
    this.gallery = const [],
    this.photoCount = 0,
    this.tags = const [],
    this.moods = const [],
    this.phone,
    this.whatsapp,
    this.lat,
    this.lng,
    this.mapX = 50,
    this.mapY = 50,
    this.sortOrder,
    this.featured = false,
    this.acceptsBookings = false,
    this.hours = const {},
    this.amenities = const {},
    this.wifiMbps,
    this.pricePerPerson,
    this.aspects = const {},
    this.likedCounts = const {},
    this.dislikedCounts = const {},
  });

  final String id;
  final String name;
  final String area;
  final PlaceCategory category;
  final String typeLabel;
  final int priceLevel;
  final String? openUntil;
  final double rating;
  final int reviewCount;
  final Color color;
  final String? coverUrl;
  final List<String> gallery;
  final int photoCount;
  final List<String> tags;
  final List<Mood> moods;
  final String? phone;
  final String? whatsapp;
  final double? lat;
  final double? lng;
  final double mapX;
  final double mapY;
  final int? sortOrder;
  final bool featured;
  final bool acceptsBookings;

  /// ISO weekday (1 = Monday … 7 = Sunday) → (opens, closes) as "HH:MM".
  /// A closing time at or before the opening time means after midnight.
  final Map<int, (String, String)> hours;
  final Set<Amenity> amenities;
  final int? wifiMbps;

  /// Typical spend for one person, in Iraqi dinars.
  final int? pricePerPerson;

  /// Average of each review aspect that has ratings.
  final Map<Aspect, double> aspects;
  final Map<String, int> likedCounts;
  final Map<String, int> dislikedCounts;

  /// Empty while nobody has said how expensive the place is.
  String get price => r'$' * priceLevel;

  /// Photos to show, cover first.
  List<String> get photos {
    if (gallery.isNotEmpty) return gallery;
    final c = coverUrl;
    return c == null ? const [] : [c];
  }

  bool get hasLocation => lat != null && lng != null;

  /// "99 Grill" reads "Grill 99" in Arabic text unless it starts with a left-to-right mark.
  static String _readable(String name) =>
      RegExp(r'^\d[^\u0600-\u06FF]*[A-Za-z][^\u0600-\u06FF]*$').hasMatch(name) ? '\u200E$name' : name;

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as String,
        name: _readable(j['name'] as String),
        area: j['area'] as String,
        category: PlaceCategory.parse(j['category'] as String),
        typeLabel: j['type_label'] as String,
        priceLevel: (j['price_level'] as num?)?.toInt() ?? 0,
        openUntil: j['open_until'] as String?,
        rating: (j['rating'] as num?)?.toDouble() ?? 0,
        reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
        color: parseHexColor(j['color'] as String?),
        coverUrl: j['cover_url'] as String?,
        gallery: ((j['gallery'] as List?) ?? const []).cast<String>(),
        photoCount: (j['photo_count'] as num?)?.toInt() ?? 0,
        tags: ((j['tags'] as List?) ?? const []).cast<String>(),
        moods: ((j['moods'] as List?) ?? const [])
            .map((m) => Mood.tryParse(m as String))
            .whereType<Mood>()
            .toList(),
        phone: j['phone'] as String?,
        whatsapp: j['whatsapp'] as String?,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        mapX: (j['map_x'] as num?)?.toDouble() ?? 50,
        mapY: (j['map_y'] as num?)?.toDouble() ?? 50,
        sortOrder: (j['sort_order'] as num?)?.toInt(),
        featured: j['featured'] as bool? ?? false,
        acceptsBookings: j['accepts_bookings'] == true,
        hours: _parseHours(j['hours']),
        amenities: ((j['amenities'] as List?) ?? const [])
            .map((a) => Amenity.tryParse(a as String))
            .whereType<Amenity>()
            .toSet(),
        wifiMbps: (j['wifi_mbps'] as num?)?.toInt(),
        pricePerPerson: (j['price_per_person'] as num?)?.toInt(),
        aspects: {
          for (final a in Aspect.values)
            if (((j['${a.name}_count'] as num?) ?? 0) > 0)
              a: ((j['${a.name}_total'] as num).toDouble()) / (j['${a.name}_count'] as num).toDouble(),
        },
        likedCounts: _parseCounts(j['liked_counts']),
        dislikedCounts: _parseCounts(j['disliked_counts']),
      );
}

Map<int, (String, String)> _parseHours(dynamic v) {
  if (v is! Map) return const {};
  final out = <int, (String, String)>{};
  v.forEach((k, w) {
    final day = int.tryParse('$k');
    if (day != null && w is List && w.length == 2) out[day] = ('${w[0]}', '${w[1]}');
  });
  return out;
}

Map<String, int> _parseCounts(dynamic v) {
  if (v is! Map) return const {};
  return {for (final e in v.entries) '${e.key}': (e.value as num).toInt()};
}

/// What a review can rate besides the overall stars.
enum Aspect {
  food('الأكل'),
  service('الخدمة'),
  ambience('الجلسة'),
  value('الأسعار');

  const Aspect(this._label);
  final String _label;
  String get label => tr(_label);
}

class Review {
  const Review({
    required this.id,
    required this.placeId,
    required this.userId,
    required this.authorName,
    required this.rating,
    required this.body,
    required this.createdAt,
    this.photoPath,
    this.videoPath,
    this.aspects = const {},
    this.liked = const [],
    this.disliked = const [],
    this.verified = false,
    this.reply,
  });

  final String id;
  final String placeId;
  final String userId;
  final String authorName;
  final int rating;
  final String body;
  final String? photoPath;
  final String? videoPath;
  final DateTime createdAt;
  final Map<Aspect, int> aspects;
  final List<String> liked;
  final List<String> disliked;

  /// The reviewer booked through the app or redeemed an offer there.
  final bool verified;

  /// The venue's public answer.
  final ReviewReply? reply;

  bool get hasPhoto => photoPath != null;
  bool get hasVideo => videoPath != null;

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id'] as String,
        placeId: j['place_id'] as String,
        userId: j['user_id'] as String,
        authorName: j['author_name'] as String? ?? tr('ضيف'),
        rating: (j['rating'] as num).toInt(),
        body: j['body'] as String,
        photoPath: j['photo_path'] as String?,
        videoPath: j['video_path'] as String?,
        createdAt: _date(j['created_at']).toLocal(),
        aspects: {
          for (final a in Aspect.values)
            if (j[a.name] != null) a: (j[a.name] as num).toInt(),
        },
        liked: ((j['liked'] as List?) ?? const []).cast<String>(),
        disliked: ((j['disliked'] as List?) ?? const []).cast<String>(),
        verified: j['verified'] as bool? ?? false,
        reply: _firstReply(j['review_replies']),
      );
}

ReviewReply? _firstReply(dynamic v) {
  final m = v is List ? (v.isEmpty ? null : v.first) : v;
  return m is Map<String, dynamic> ? ReviewReply.fromJson(m) : null;
}

class ReviewReply {
  final String? authorId;
  const ReviewReply({this.authorId, required this.body, required this.createdAt});
  final String body;
  final DateTime createdAt;

  factory ReviewReply.fromJson(Map<String, dynamic> j) =>
      ReviewReply(authorId: j['author_id'] as String?, body: j['body'] as String, createdAt: _date(j['created_at']).toLocal());
}

class Trip {
  const Trip({required this.id, required this.title, required this.date, required this.placeIds});

  final String id;
  final String title;
  final DateTime date;

  /// Stops in visiting order.
  final List<String> placeIds;

  factory Trip.fromJson(Map<String, dynamic> j) {
    final stops = ((j['trip_stops'] as List?) ?? const []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as num).compareTo(b['position'] as num));
    return Trip(
      id: j['id'] as String,
      title: j['title'] as String,
      date: _date(j['trip_date']),
      placeIds: stops.map((s) => s['place_id'] as String).toList(),
    );
  }
}

enum BookingStatus {
  pending('بانتظار التأكيد'),
  confirmed('مؤكد'),
  cancelled('ملغي');

  const BookingStatus(this._label);
  final String _label;
  String get label => tr(_label);

  static BookingStatus parse(String v) =>
      BookingStatus.values.firstWhere((s) => s.name == v, orElse: () => BookingStatus.pending);
}

class Booking {
  const Booking({
    required this.id,
    required this.placeId,
    required this.userId,
    required this.date,
    required this.time,
    required this.people,
    required this.status,
    this.placeName,
    this.note,
    this.attended = false,
  });

  final String id;
  final String placeId;
  final String userId;
  final String? placeName;
  final DateTime date;

  /// "HH:MM"
  final String time;
  final int people;
  final BookingStatus status;
  final String? note;

  /// The venue marked the guest as arrived, which gives the guest points.
  final bool attended;

  factory Booking.fromJson(Map<String, dynamic> j) {
    final place = j['places'] as Map<String, dynamic>?;
    final t = j['booking_time'] as String;
    return Booking(
      id: j['id'] as String,
      placeId: j['place_id'] as String,
      userId: j['user_id'] as String,
      placeName: place?['name'] as String?,
      date: _date(j['booking_date']),
      time: t.length >= 5 ? t.substring(0, 5) : t,
      people: (j['people'] as num).toInt(),
      status: BookingStatus.parse(j['status'] as String),
      note: j['note'] as String?,
      attended: j['attended_at'] != null,
    );
  }
}

class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    required this.points,
    required this.notifications,
    required this.createdAt,
    this.friendCode,
    this.isAdmin = false,
  });

  final String id;
  final String displayName;
  final int points;
  final bool notifications;
  final DateTime createdAt;

  /// Short code friends type to follow you.
  final String? friendCode;

  /// Can make other accounts owners or staff of a place (the admin page).
  final bool isAdmin;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        points: (j['points'] as num).toInt(),
        notifications: j['notifications'] as bool? ?? true,
        createdAt: _date(j['created_at']),
        friendCode: j['friend_code'] as String?,
        isAdmin: j['is_admin'] as bool? ?? false,
      );
}

class PointsEntry {
  const PointsEntry({required this.amount, required this.reason, required this.createdAt});

  final int amount;
  final String reason;
  final DateTime createdAt;

  factory PointsEntry.fromJson(Map<String, dynamic> j) => PointsEntry(
        amount: (j['amount'] as num).toInt(),
        reason: j['reason'] as String,
        createdAt: _date(j['created_at']).toLocal(),
      );
}

class SavedList {
  const SavedList({required this.id, required this.name, required this.placeIds});

  final String id;
  final String name;
  final List<String> placeIds;

  factory SavedList.fromJson(Map<String, dynamic> j) {
    final items = ((j['saved_list_places'] as List?) ?? const []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as num).compareTo(b['position'] as num));
    return SavedList(
      id: j['id'] as String,
      name: j['name'] as String,
      placeIds: items.map((i) => i['place_id'] as String).toList(),
    );
  }
}

/// An account found by the admin page, by its sign-in email.
class FoundAccount {
  const FoundAccount({required this.id, required this.name, required this.email});
  final String id;
  final String name;
  final String email;

  factory FoundAccount.fromJson(Map<String, dynamic> j) =>
      FoundAccount(id: j['id'] as String, name: j['display_name'] as String, email: j['email'] as String);
}

/// One owner or staff member of a place, as the admin page lists them.
class AdminMember {
  const AdminMember({
    required this.placeId,
    required this.placeName,
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
  });
  final String placeId;
  final String placeName;
  final String userId;
  final String name;
  final String email;
  final String role;

  bool get isOwner => role == 'owner';

  factory AdminMember.fromJson(Map<String, dynamic> j) => AdminMember(
        placeId: j['place_id'] as String,
        placeName: j['place_name'] as String,
        userId: j['user_id'] as String,
        name: j['display_name'] as String,
        email: j['email'] as String? ?? '',
        role: j['role'] as String,
      );
}

class Membership {
  const Membership({required this.placeId, required this.placeName, required this.role});

  final String placeId;
  final String placeName;
  final String role;

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        placeId: j['place_id'] as String,
        placeName: (j['places'] as Map<String, dynamic>?)?['name'] as String? ?? j['place_id'] as String,
        role: j['role'] as String,
      );
}


class MenuItem {
  const MenuItem({
    required this.id,
    required this.placeId,
    required this.section,
    required this.name,
    this.description,
    this.price,
    this.photoUrl,
    this.popular = false,
    this.position = 0,
    this.available = true,
  });

  final String id;
  final String placeId;
  final String section;
  final String name;
  final String? description;

  /// Iraqi dinars.
  final int? price;
  final String? photoUrl;
  final bool popular;
  final int position;
  final bool available;

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as String,
        placeId: j['place_id'] as String,
        section: j['section'] as String? ?? tr('المنيو'),
        name: j['name'] as String,
        description: j['description'] as String?,
        price: (j['price'] as num?)?.toInt(),
        photoUrl: j['photo_url'] as String?,
        popular: j['popular'] as bool? ?? false,
        position: (j['position'] as num?)?.toInt() ?? 0,
        available: j['available'] as bool? ?? true,
      );
}

class Offer {
  const Offer({
    required this.id,
    required this.placeId,
    required this.title,
    this.details,
    this.minPoints = 0,
    this.endsAt,
    this.active = true,
  });

  final String id;
  final String placeId;
  final String title;
  final String? details;
  final int minPoints;
  final DateTime? endsAt;
  final bool active;

  factory Offer.fromJson(Map<String, dynamic> j) => Offer(
        id: j['id'] as String,
        placeId: j['place_id'] as String,
        title: j['title'] as String,
        details: j['details'] as String?,
        minPoints: (j['min_points'] as num?)?.toInt() ?? 0,
        endsAt: j['ends_at'] == null ? null : _date(j['ends_at']).toLocal(),
        active: j['active'] as bool? ?? true,
      );
}

/// A one-time code a guest shows the cashier.
class Redemption {
  const Redemption({required this.id, required this.placeId, required this.code, required this.expiresAt, this.offerId, this.redeemedAt});

  final String id;
  final String? offerId;
  final String placeId;
  final String code;
  final DateTime expiresAt;
  final DateTime? redeemedAt;

  factory Redemption.fromJson(Map<String, dynamic> j) => Redemption(
        id: j['id'] as String,
        offerId: j['offer_id'] as String?,
        placeId: j['place_id'] as String,
        code: j['code'] as String,
        expiresAt: _date(j['expires_at']).toLocal(),
        redeemedAt: j['redeemed_at'] == null ? null : _date(j['redeemed_at']).toLocal(),
      );
}

enum EventKind {
  match('مباراة', AppIcons.sportscourt),
  music('موسيقى', AppIcons.music_note_2),
  opening('افتتاح', AppIcons.sparkles),
  other('فعالية', AppIcons.calendar);

  const EventKind(this._label, this.icon);
  final String _label;
  String get label => tr(_label);
  final IconData icon;

  static EventKind parse(String? v) =>
      EventKind.values.firstWhere((k) => k.name == v, orElse: () => EventKind.other);
}

/// Something happening at a place: a match on a big screen, a music night…
class CityEvent {
  const CityEvent({required this.id, required this.placeId, required this.kind, required this.title, required this.startsAt, this.details});

  final String id;
  final String placeId;
  final EventKind kind;
  final String title;
  final String? details;
  final DateTime startsAt;

  factory CityEvent.fromJson(Map<String, dynamic> j) => CityEvent(
        id: j['id'] as String,
        placeId: j['place_id'] as String,
        kind: EventKind.parse(j['kind'] as String?),
        title: j['title'] as String,
        details: j['details'] as String?,
        startsAt: _date(j['starts_at']).toLocal(),
      );
}

class LeaderRow {
  const LeaderRow({required this.userId, required this.name, required this.points, required this.rank});
  final String userId;
  final String name;
  final int points;
  final int rank;

  factory LeaderRow.fromJson(Map<String, dynamic> j) => LeaderRow(
        userId: j['user_id'] as String,
        name: j['display_name'] as String? ?? tr('ضيف'),
        points: (j['points'] as num).toInt(),
        rank: (j['rank'] as num).toInt(),
      );
}

/// Someone you follow (or could follow).
class Friend {
  const Friend({required this.id, required this.name, this.points = 0});
  final String id;
  final String name;
  final int points;

  factory Friend.fromJson(Map<String, dynamic> j) => Friend(
        id: j['id'] as String,
        name: j['display_name'] as String? ?? tr('ضيف'),
        points: (j['points'] as num?)?.toInt() ?? 0,
      );
}

/// The venue dashboard's numbers for the last 30 days, with the 30 before.
class PlaceStats {
  const PlaceStats({
    required this.views,
    required this.viewsPrev,
    required this.calls,
    required this.callsPrev,
    required this.whatsapp,
    required this.whatsappPrev,
    required this.directions,
    required this.bookings,
    required this.redemptions,
    required this.reviews,
    required this.byWeekday,
  });

  final int views, viewsPrev, calls, callsPrev, whatsapp, whatsappPrev, directions, bookings, redemptions, reviews;

  /// ISO weekday → bookings.
  final Map<int, int> byWeekday;

  /// Guests the app brought: bookings plus codes redeemed at the till.
  int get broughtGuests => bookings + redemptions;

  factory PlaceStats.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    final w = j['by_weekday'];
    return PlaceStats(
      views: n('views'),
      viewsPrev: n('views_prev'),
      calls: n('calls'),
      callsPrev: n('calls_prev'),
      whatsapp: n('whatsapp'),
      whatsappPrev: n('whatsapp_prev'),
      directions: n('directions'),
      bookings: n('bookings'),
      redemptions: n('redemptions'),
      reviews: n('reviews'),
      byWeekday: w is Map ? {for (final e in w.entries) int.parse('${e.key}'): (e.value as num).toInt()} : const {},
    );
  }
}
