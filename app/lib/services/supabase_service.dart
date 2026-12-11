import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';

/// Every Supabase call the app makes lives here, so screens never touch
/// table names or query syntax directly.
class Repository {
  Repository([SupabaseClient? client]) : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  User? get currentUser => _db.auth.currentUser;
  Stream<AuthState> get authChanges => _db.auth.onAuthStateChange;

  // ---------------------------------------------------------------- auth
  Future<void> signIn(String email, String password) =>
      _db.auth.signInWithPassword(email: email.trim(), password: password);

  /// Returns true when the account is active immediately, false when the user
  /// still has to confirm their e-mail.
  Future<bool> signUp(String email, String password, String name) async {
    final res = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': name.trim()},
    );
    return res.session != null;
  }

  Future<void> signOut() => _db.auth.signOut();

  // ---------------------------------------------------------------- places
  Future<List<Place>> places() async {
    final rows = await _db.from('places').select().eq('is_active', true).order('featured', ascending: false).order('rating', ascending: false);
    return rows.map(Place.fromJson).toList();
  }

  Future<Place> place(String id) async {
    final row = await _db.from('places').select().eq('id', id).single();
    return Place.fromJson(row);
  }

  // ---------------------------------------------------------------- profile & points
  Future<Profile?> myProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    final row = await _db.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  Future<void> updateProfile({String? displayName, bool? notifications}) async {
    final uid = currentUser!.id;
    await _db.from('profiles').update({
      if (displayName != null) 'display_name': displayName.trim(),
      if (notifications != null) 'notifications': notifications,
    }).eq('id', uid);
  }

  Future<List<PointsEntry>> pointsHistory() async {
    final rows = await _db.from('points_ledger').select().order('created_at', ascending: false).limit(50);
    return rows.map(PointsEntry.fromJson).toList();
  }

  // ---------------------------------------------------------------- favorites & lists
  Future<Set<String>> favorites() async {
    if (currentUser == null) return {};
    final rows = await _db.from('favorites').select('place_id');
    return rows.map((r) => r['place_id'] as String).toSet();
  }

  Future<void> addFavorite(String placeId) => _db.from('favorites').insert({'place_id': placeId});

  Future<void> removeFavorite(String placeId) =>
      _db.from('favorites').delete().eq('place_id', placeId).eq('user_id', currentUser!.id);

  Future<List<SavedList>> savedLists() async {
    final rows = await _db.from('saved_lists').select('id, name, saved_list_places(place_id, position)').order('created_at');
    return rows.map(SavedList.fromJson).toList();
  }

  Future<void> createList(String name, List<String> placeIds) async {
    final row = await _db.from('saved_lists').insert({'name': name.trim()}).select('id').single();
    if (placeIds.isEmpty) return;
    await _db.from('saved_list_places').insert([
      for (var i = 0; i < placeIds.length; i++) {'list_id': row['id'], 'place_id': placeIds[i], 'position': i},
    ]);
  }

  Future<void> deleteList(String id) => _db.from('saved_lists').delete().eq('id', id);

  // ---------------------------------------------------------------- reviews
  Future<List<Review>> reviewsFor(String placeId, {int limit = 20}) async {
    final rows = await _db.from('reviews').select().eq('place_id', placeId).order('created_at', ascending: false).limit(limit);
    return rows.map(Review.fromJson).toList();
  }

  Future<List<Review>> myReviews() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final rows = await _db.from('reviews').select().eq('user_id', uid).order('created_at', ascending: false);
    return rows.map(Review.fromJson).toList();
  }

  /// Uploads optional media, then inserts the review. Points are awarded by the
  /// database trigger; the returned value is the expected amount for the UI.
  Future<int> addReview({
    required String placeId,
    required int rating,
    required String body,
    MediaUpload? photo,
    MediaUpload? video,
  }) async {
    final photoPath = photo == null ? null : await _upload(photo);
    final videoPath = video == null ? null : await _upload(video);
    await _db.from('reviews').insert({
      'place_id': placeId,
      'rating': rating,
      'body': body.trim(),
      'photo_path': photoPath,
      'video_path': videoPath,
    });
    return Points.forReview(photo: photoPath != null, video: videoPath != null);
  }

  Future<String> _upload(MediaUpload m) async {
    final path = '${currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}_${m.fileName}';
    await _db.storage.from(AppConfig.mediaBucket).uploadBinary(
          path,
          m.bytes,
          fileOptions: FileOptions(contentType: m.contentType, upsert: false),
        );
    return path;
  }

  String mediaUrl(String path) => _db.storage.from(AppConfig.mediaBucket).getPublicUrl(path);

  // ---------------------------------------------------------------- trips
  Future<List<Trip>> trips() async {
    if (currentUser == null) return [];
    final rows = await _db.from('trips').select('id, title, trip_date, trip_stops(place_id, position)').order('trip_date');
    return rows.map(Trip.fromJson).toList();
  }

  Future<void> createTrip(String title, DateTime date, List<String> placeIds) =>
      _db.rpc('create_trip', params: {'p_title': title.trim(), 'p_date': isoDate(date), 'p_place_ids': placeIds});

  Future<void> deleteTrip(String id) => _db.from('trips').delete().eq('id', id);

  // ---------------------------------------------------------------- bookings
  Future<List<Booking>> myBookings() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final rows = await _db.from('bookings').select('*, places(name)').eq('user_id', uid).order('booking_date', ascending: false);
    return rows.map(Booking.fromJson).toList();
  }

  Future<void> createBooking({required String placeId, required DateTime date, required String time, required int people, String? note}) =>
      _db.from('bookings').insert({
        'place_id': placeId,
        'booking_date': isoDate(date),
        'booking_time': time,
        'people': people,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  Future<void> setBookingStatus(String id, BookingStatus status) =>
      _db.from('bookings').update({'status': status.name}).eq('id', id);

  // ---------------------------------------------------------------- venue owners
  Future<List<Membership>> myMemberships() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final rows = await _db.from('place_members').select('place_id, role, places(name)').eq('user_id', uid);
    return rows.map(Membership.fromJson).toList();
  }

  /// Upcoming bookings for a venue, with each guest's display name.
  Future<List<(Booking, String)>> venueBookings(String placeId) async {
    final rows = await _db
        .from('bookings')
        .select('*, places(name)')
        .eq('place_id', placeId)
        .gte('booking_date', isoDate(DateTime.now()))
        .order('booking_date')
        .order('booking_time');
    final bookings = rows.map(Booking.fromJson).toList();
    final ids = bookings.map((b) => b.userId).toSet().toList();
    final names = <String, String>{};
    if (ids.isNotEmpty) {
      final profiles = await _db.from('profiles').select('id, display_name').inFilter('id', ids);
      for (final p in profiles) {
        names[p['id'] as String] = p['display_name'] as String;
      }
    }
    return [for (final b in bookings) (b, names[b.userId] ?? 'ضيف')];
  }

  Future<void> updateVenue(String placeId, {String? openUntil, String? phone, String? whatsapp}) =>
      _db.from('places').update({
        if (openUntil != null) 'open_until': openUntil.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (whatsapp != null) 'whatsapp': whatsapp.trim(),
      }).eq('id', placeId);
}

class MediaUpload {
  const MediaUpload({required this.bytes, required this.fileName, required this.contentType});
  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

/// Turns Supabase / network errors into a short Arabic message.
String friendlyError(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'الإيميل أو الرمز غلط';
    if (m.contains('already registered')) return 'هذا الإيميل مسجّل من قبل';
    if (m.contains('email not confirmed')) return 'أكّد إيميلك أول، دز لك رابط';
    if (m.contains('not authorized')) return 'ما گدرنا ندزلك إيميل التأكيد هسة. جرّب بعد شوية';
    if (m.contains('rate limit') || m.contains('too many')) return 'محاولات كثيرة، جرّب بعد شوية';
    if (m.contains('email') && m.contains('invalid')) return 'الإيميل مو صحيح، اكتب إيميلك الحقيقي';
    if (m.contains('password')) return 'الرمز لازم يكون 6 أحرف على الأقل';
    return e.message;
  }
  if (e is PostgrestException) {
    if (e.code == '23505') return 'سويتها من قبل';
    if (e.code == 'P0001') return e.message;
    if (e.code == '42501') return 'ما عندك صلاحية لهالعملية';
    return 'صار خطأ بالسيرفر، جرّب مرة ثانية';
  }
  if (e is StorageException) return 'ما گدرنا نرفع الملف: ${e.message}';
  return 'تأكد من الإنترنت وجرّب مرة ثانية';
}
