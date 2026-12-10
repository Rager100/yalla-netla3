import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';

Place _place(String id, {String name = 'مكان', PlaceCategory cat = PlaceCategory.cafe, List<Mood> moods = const [], List<String> tags = const []}) =>
    Place(
      id: id,
      name: name,
      area: 'الكرادة',
      category: cat,
      typeLabel: 'كافيه',
      priceLevel: 2,
      rating: 4.5,
      reviewCount: 10,
      color: const Color(0xFF333333),
      moods: moods,
      tags: tags,
    );

Review _review({String placeId = 'a', DateTime? at, bool photo = false, bool video = false}) => Review(
      id: 'r',
      placeId: placeId,
      userId: 'u',
      authorName: 'علي',
      rating: 5,
      body: 'تجربة ممتازة جداً',
      createdAt: at ?? DateTime(2026, 12, 3),
      photoPath: photo ? 'u/p.jpg' : null,
      videoPath: video ? 'u/v.mp4' : null,
    );

void main() {
  group('points', () {
    test('match the database trigger: 20 + 10 photo + 30 video', () {
      expect(Points.forReview(), 20);
      expect(Points.forReview(photo: true), 30);
      expect(Points.forReview(photo: true, video: true), 60);
    });

    test('achievements unlock from own reviews', () {
      expect(achievements([]).every((a) => !a.done), isTrue);
      expect(achievements([_review(photo: true)]).map((a) => a.done).toList(), [true, true, false]);
    });

    test('monthly progress counts distinct places in the month', () {
      final now = DateTime(2026, 12, 15);
      final rs = [
        _review(placeId: 'a', at: DateTime(2026, 12, 2)),
        _review(placeId: 'a', at: DateTime(2026, 12, 3)),
        _review(placeId: 'b', at: DateTime(2026, 12, 4)),
        _review(placeId: 'c', at: DateTime(2026, 11, 30)),
      ];
      expect(monthlyProgress(rs, now), 2);
    });

    test('levels', () {
      expect(levelFor(0).title, 'عضو');
      expect(levelFor(260).title, 'مستكشف');
      expect(nextLevel(260)!.min, 500);
      expect(nextLevel(5000), isNull);
    });
  });

  group('search', () {
    test('normalises Arabic letter variants', () {
      expect(normalizeArabic('أماكن'), normalizeArabic('اماكن'));
      expect(normalizeArabic('قهوة'), normalizeArabic('قهوه'));
      expect(normalizeArabic('مستشفى'), normalizeArabic('مستشفي'));
    });

    test('filters by text, mood and category', () {
      final places = [
        _place('tigris', name: 'كافيه على دجلة', moods: [Mood.romantic]),
        _place('grill', name: 'مشويات', cat: PlaceCategory.restaurant, moods: [Mood.family], tags: ['جلسات خارجية']),
      ];
      expect(filterPlaces(places, query: 'دجله').map((p) => p.id), ['tigris']);
      expect(filterPlaces(places, query: 'جلسات').map((p) => p.id), ['grill']);
      expect(filterPlaces(places, mood: Mood.family).map((p) => p.id), ['grill']);
      expect(filterPlaces(places, category: PlaceCategory.cafe).map((p) => p.id), ['tigris']);
      expect(filterPlaces(places, query: 'ماكو'), isEmpty);
    });
  });

  group('formatting', () {
    test('Iraqi month and day names', () {
      expect(formatDate(DateTime(2026, 12, 11)), 'الجمعة 11 كانون الأول');
      expect(formatDate(DateTime(2026, 11, 20), withDay: false), '20 تشرين الثاني');
    });

    test('relative days', () {
      final now = DateTime(2026, 12, 5, 18);
      expect(relativeDay(DateTime(2026, 12, 5, 9), now), 'اليوم');
      expect(relativeDay(DateTime(2026, 12, 4), now), 'أمس');
      expect(relativeDay(DateTime(2026, 12, 3), now), 'قبل يومين');
      expect(relativeDay(DateTime(2026, 11, 28), now), 'قبل أسبوع');
    });

    test('counts', () {
      expect(countLabel(1), 'مكان واحد');
      expect(countLabel(2), 'مكانين');
      expect(countLabel(5), '5 أماكن');
      expect(countLabel(12), '12 مكان');
      expect(formatCount(1240), '1,240');
      expect(formatCount(999), '999');
      expect(formatCount(1234567), '1,234,567');
      expect(isoDate(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });

  group('models', () {
    test('Place.fromJson parses a Supabase row', () {
      final p = Place.fromJson({
        'id': 'grill-karrada',
        'name': 'مشويات على الفحم',
        'area': 'الكرادة',
        'category': 'restaurant',
        'type_label': 'مطعم عراقي',
        'price_level': 2,
        'open_until': '12 بالليل',
        'rating': 4.9,
        'review_count': 1240,
        'color': '#B5654A',
        'tags': ['عائلي'],
        'moods': ['family', 'unknown'],
        'map_x': 31,
        'map_y': 43,
        'featured': true,
      });
      expect(p.category, PlaceCategory.restaurant);
      expect(p.price, r'$$');
      expect(p.moods, [Mood.family]);
      expect(p.color, const Color(0xFFB5654A));
      expect(p.mapX, 31.0);
    });

    test('Trip.fromJson orders stops by position', () {
      final t = Trip.fromJson({
        'id': 't',
        'title': 'طلعة',
        'trip_date': '2026-12-11',
        'trip_stops': [
          {'place_id': 'b', 'position': 1},
          {'place_id': 'a', 'position': 0},
        ],
      });
      expect(t.placeIds, ['a', 'b']);
      expect(t.date, DateTime(2026, 12, 11));
    });

    test('Booking.fromJson trims seconds and reads the place name', () {
      final b = Booking.fromJson({
        'id': 'x',
        'place_id': 'p',
        'user_id': 'u',
        'booking_date': '2026-12-06',
        'booking_time': '20:00:00',
        'people': 4,
        'status': 'confirmed',
        'places': {'name': 'مطعم الشام'},
      });
      expect(b.time, '20:00');
      expect(b.status, BookingStatus.confirmed);
      expect(b.placeName, 'مطعم الشام');
    });

    test('Place photos: gallery first, else the cover', () {
      final base = {
        'id': 'p',
        'name': 'مكان',
        'area': 'المنصور',
        'category': 'cafe',
        'type_label': 'كافيه',
      };
      expect(Place.fromJson({...base, 'gallery': ['a', 'b'], 'cover_url': 'c'}).photos, ['a', 'b']);
      expect(Place.fromJson({...base, 'cover_url': 'c'}).photos, ['c']);
      expect(Place.fromJson(base).photos, isEmpty);
      expect(Place.fromJson({...base, 'lat': 33.3, 'lng': 44.4}).hasLocation, isTrue);
      expect(Place.fromJson(base).hasLocation, isFalse);
    });
  });

  group('place page helpers', () {
    test('12-hour times with Arabic AM/PM', () {
      expect(formatTime12('20:30'), '8:30 م');
      expect(formatTime12('09:00'), '9:00 ص');
      expect(formatTime12('12:00'), '12:00 م');
      expect(formatTime12('00:15'), '12:15 ص');
    });

    test('rank within the category, best rated first', () {
      Place rated(String id, double r, {PlaceCategory cat = PlaceCategory.cafe}) => Place(
            id: id,
            name: id,
            area: 'الكرادة',
            category: cat,
            typeLabel: 'كافيه',
            priceLevel: 2,
            rating: r,
            reviewCount: 10,
            color: const Color(0xFF333333),
          );
      final a = rated('a', 4.2);
      final b = rated('b', 4.8);
      final c = rated('c', 4.5);
      final grill = rated('grill', 5.0, cat: PlaceCategory.restaurant);
      final all = [a, b, c, grill];
      expect(categoryRank(all, b), (1, 3));
      expect(categoryRank(all, a), (3, 3));
      expect(categoryRank(all, grill), (1, 1));
    });

    test('Unsplash photos are resized, other URLs untouched', () {
      const u = 'https://images.unsplash.com/photo-1';
      expect(sizedPhoto(u, 100, 3), '$u?w=400&q=75&auto=format&fit=crop');
      expect(sizedPhoto(u, 390, 2), '$u?w=800&q=75&auto=format&fit=crop');
      expect(sizedPhoto(u, 390, 3), '$u?w=1200&q=75&auto=format&fit=crop');
      expect(sizedPhoto('https://example.com/a.jpg', 390, 3), 'https://example.com/a.jpg');
    });

    test('weekday names', () {
      expect(weekdayName(DateTime(2026, 12, 11)), 'الجمعة');
    });

    test('points keep their plus sign in front inside Arabic text', () {
      expect(plusPoints(20), '\u2066+20\u2069');
    });
  });
}
