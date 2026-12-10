import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

enum PlaceCategory {
  restaurant('مطاعم', 'مطعم'),
  cafe('كافيهات', 'كافيه'),
  entertainment('ترفيه', 'مكان ترفيه');

  const PlaceCategory(this.label, this.singular);

  /// Plural label, used for filters and section titles ("مطاعم").
  final String label;
  final String singular;

  static PlaceCategory parse(String v) =>
      PlaceCategory.values.firstWhere((c) => c.name == v, orElse: () => PlaceCategory.restaurant);

  /// Line icons that sit well next to CupertinoIcons.
  IconData get icon => switch (this) {
        PlaceCategory.restaurant => Icons.restaurant_outlined,
        PlaceCategory.cafe => Icons.local_cafe_outlined,
        PlaceCategory.entertainment => CupertinoIcons.gamecontroller,
      };
}

enum Mood {
  family('عائلي', 'العائلات'),
  youth('شباب', 'الشباب'),
  romantic('رومانسي', 'الأزواج'),
  work('شغل', 'الشغل والدراسة'),
  night('سهرة', 'السهرات');

  const Mood(this.label, this.audience);
  final String label;

  /// Who or what the place suits: "يناسب العائلات".
  final String audience;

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
    this.featured = false,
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
  final bool featured;

  String get price => r'$' * priceLevel;

  /// Photos to show, cover first.
  List<String> get photos {
    if (gallery.isNotEmpty) return gallery;
    final c = coverUrl;
    return c == null ? const [] : [c];
  }

  bool get hasLocation => lat != null && lng != null;

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as String,
        name: j['name'] as String,
        area: j['area'] as String,
        category: PlaceCategory.parse(j['category'] as String),
        typeLabel: j['type_label'] as String,
        priceLevel: (j['price_level'] as num?)?.toInt() ?? 2,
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
        featured: j['featured'] as bool? ?? false,
      );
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

  bool get hasPhoto => photoPath != null;
  bool get hasVideo => videoPath != null;

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id'] as String,
        placeId: j['place_id'] as String,
        userId: j['user_id'] as String,
        authorName: j['author_name'] as String? ?? 'ضيف',
        rating: (j['rating'] as num).toInt(),
        body: j['body'] as String,
        photoPath: j['photo_path'] as String?,
        videoPath: j['video_path'] as String?,
        createdAt: _date(j['created_at']).toLocal(),
      );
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

  const BookingStatus(this.label);
  final String label;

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
    );
  }
}

class Profile {
  const Profile({required this.id, required this.displayName, required this.points, required this.notifications, required this.createdAt});

  final String id;
  final String displayName;
  final int points;
  final bool notifications;
  final DateTime createdAt;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        points: (j['points'] as num).toInt(),
        notifications: j['notifications'] as bool? ?? true,
        createdAt: _date(j['created_at']),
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
