import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// Every Supabase call the app makes lives here, so screens never touch
/// table names or query syntax directly.
String? recoveryHash(String input){
 final link=Uri.tryParse(input);
 final origin=Uri.parse(AppConfig.supabaseUrl);
 if(link==null||link.scheme!='https'||link.host!=origin.host||link.port!=origin.port||link.userInfo.isNotEmpty||link.path!='/auth/v1/verify'||link.queryParameters['type']!='recovery')return null;
 final hash=link.queryParameters['token'];
 return hash!=null&&hash.isNotEmpty?hash:null;
}
class Repository {
 Future<void> requestRecovery(String email)=>_db.auth.resetPasswordForEmail(email,redirectTo:'yallanetla3://app/reset-password');
 Future<void> verifyRecovery(String email,String input)async{
 final hash=recoveryHash(input);
 if(hash!=null){
 await _db.auth.verifyOTP(type:OtpType.recovery,tokenHash:hash);
 }else if(RegExp(r'^[0-9]{6,10}$').hasMatch(input)){
 await _db.auth.verifyOTP(type:OtpType.recovery,email:email,token:input);
 }else{throw const FormatException();}
 }
 Future<void> changePassword(String password)async{await _db.auth.updateUser(UserAttributes(password:password));}

  Repository([SupabaseClient? client]) : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  User? get currentUser => _db.auth.currentUser;
  Stream<AuthState> get authChanges => _db.auth.onAuthStateChange;

  // ---------------------------------------------------------------- auth
  Future<void> signIn(String email, String password) =>
      _db.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);

  /// Returns true when the account is active immediately, false when the user
  /// still has to confirm their e-mail.
  Future<bool> signUp(String email, String password, String name) async {
    final res = await _db.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'display_name': name.trim()},
    );
    return res.session != null;
  }

  Future<void> resendConfirmation(String email) async {
    await _db.auth.resend(email: email.trim().toLowerCase(), type: OtpType.signup);
  }

  Future<void> signOut() => _db.auth.signOut();

  /// Deletes the account and everything it owns, then signs out locally.
  Future<void> deleteAccount() async {
    final uid=currentUser!.id;
    final bucket=_db.storage.from(AppConfig.mediaBucket);
    String? previous;
    while(true){
      final files=await bucket.list(path:uid);
      if(files.isEmpty)break;
      if(previous==files.first.name||currentUser?.id!=uid)throw StateError('Could not clear uploads');
      previous=files.first.name;
      await bucket.remove([for(final f in files)'$uid/${f.name}']);
    }
    if(currentUser?.id!=uid)throw StateError('Session changed');
    await _db.rpc('delete_my_account');
    await _db.auth.signOut(scope: SignOutScope.local);
  }

  /// Native Sign in with Apple. Needs the Apple provider switched on in
  /// Supabase (Authentication → Providers → Apple, Client ID = the bundle id).
  Future<void> signInWithApple() async {
    final rawNonce = _db.auth.generateRawNonce();
    final hashed = sha256.convert(utf8.encode(rawNonce)).toString();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: [AppleIDAuthorizationScopes.fullName, AppleIDAuthorizationScopes.email],
      nonce: hashed,
    );
    final idToken = credential.identityToken;
    if (idToken == null) throw AuthException(tr('Apple لم يرجّع رمز الدخول'));
    await _db.auth.signInWithIdToken(provider: OAuthProvider.apple, idToken: idToken, nonce: rawNonce);
    // Apple shares the name only the first time; keep it.
    final name = [credential.givenName, credential.familyName].whereType<String>().join(' ').trim();
    if (name.isNotEmpty) {
      await updateProfile(displayName: String.fromCharCodes(name.runes.take(40)));
    }
  }

  // ---------------------------------------------------------------- places
  // During a rolling deployment, keep discovery working on the previous
  // schema. Missing booking eligibility must never enable a booking.
  Future<T> _readVenue<T>(Future<T> Function(String) read) async {
    try {
      return await read('*,accepts_bookings');
    } on PostgrestException catch (e) {
      if (!e.message.contains('accepts_bookings') ||
          !const {'42703', 'PGRST204'}.contains(e.code)) rethrow;
      return read('*');
    }
  }

  Future<Map<String, dynamic>> homeSettings() async {
    final row = await _db.from('app_settings').select('data').eq('id', 1).single();
    return Map<String, dynamic>.from(row['data'] as Map);
  }

  /// Admin only: replaces the saved settings.
  Future<void> saveSettings(Map<String, dynamic> data) => _db.rpc('admin_save_settings', params: {'p': data});

  /// Admin only: the venues that are hidden from the app.
  Future<List<Place>> hiddenPlaces() async {
    final rows = await _db.rpc('admin_places') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        if (r['is_active'] == false && r['is_demo'] != true) Place.fromJson(r)
    ];
  }

  /// Admin only: takes a review down, with its open reports.
  Future<void> adminDeleteReview(String id) => _db.rpc('admin_delete_review', params: {'p_id': id});

  /// A picture for the home page. Returns its public address.
  Future<String> uploadPicture(Uint8List png) async =>
      mediaUrl(await _upload(MediaUpload(bytes: png, fileName: 'home.png', contentType: 'image/png')));

  Future<List<Place>> places() async {
    final rows = await _readVenue((columns) => _db.from('places').select(columns)
        .eq('is_active', true).order('featured', ascending: false).order('rating', ascending: false));
    return rows.map(Place.fromJson).toList();
  }

  Future<Place> place(String id) async {
    final row = await _readVenue((columns) => _db.from('places').select(columns).eq('id', id).single());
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
    }).eq('id', uid).select('id').single();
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


 Future<void> reportContent(String id,bool reply,String reason,String details) async {
 await _db.from('content_reports').insert({'review_id':id,'target':reply?'reply':'review','reason':reason,'details':details});
 }
 Future<void> blockUser(String id)async{await _db.from('user_blocks').insert({'blocked_id':id});}
 Future<void> unblockUser(String id)async{await _db.from('user_blocks').delete().eq('blocked_id',id).eq('blocker_id',currentUser!.id);}
 Future<List<Map<String,dynamic>>> safetyItems(bool admin)async{
 final items=await _db.rpc(admin?'admin_reports':'blocked_users');
 return (items as List).cast<Map<String,dynamic>>();
 }
 Future<void> handleReport(String id,String action)async{
 await _db.rpc('admin_handle_report',params:{'p_id':id,'p_action':action});
 }

  static const _reviewCols = '*, review_replies(author_id,body, created_at)';

  Future<List<Review>> reviewsFor(String placeId, {int limit = 20}) async {
    final rows = await _db.from('reviews').select(_reviewCols).eq('place_id', placeId).order('created_at', ascending: false).limit(limit);
    return rows.map(Review.fromJson).toList();
  }

  /// Newest reviews that came with a video, for the videos feed.
  Future<List<Review>> videoReviews() async {
    final rows = await _db
        .from('reviews')
        .select(_reviewCols)
        .not('video_path', 'is', null)
        .order('created_at', ascending: false)
        .limit(20);
    return rows.map(Review.fromJson).toList();
  }

  Future<List<Review>> myReviews() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final rows = await _db.from('reviews').select(_reviewCols).eq('user_id', uid).order('created_at', ascending: false);
    return rows.map(Review.fromJson).toList();
  }

  /// Uploads optional media, then inserts the review. The database gives the points,
  /// once per venue; the returned value is what it really gave.
  Future<int> addReview({
    required String placeId,
    required int rating,
    required String body,
    MediaUpload? photo,
    MediaUpload? video,
    Map<Aspect, int> aspects = const {},
    List<String> liked = const [],
    List<String> disliked = const [],
  }) async {
    String? photoPath,videoPath;
    final String id;
    try{
    photoPath = photo == null ? null : await _upload(photo);
    videoPath = video == null ? null : await _upload(video);
    final row = await _db.from('reviews').insert({
      'place_id': placeId,
      'rating': rating,
      'body': body.trim(),
      'photo_path': photoPath,
      'video_path': videoPath,
      for (final e in aspects.entries) e.key.name: e.value,
      'liked': liked,
      'disliked': disliked,
    }).select('id').single();
    id = row['id'] as String;
    }on PostgrestException {
      final paths=[if(photoPath!=null)photoPath,if(videoPath!=null)videoPath];
      if(paths.isNotEmpty){
        try{await _db.storage.from(AppConfig.mediaBucket).remove(paths);}catch(_){}
      }
      rethrow;
    }
    try {
      final given = await _db.from('points_ledger').select('amount').eq('review_id', id).maybeSingle();
      return (given?['amount'] as num?)?.toInt() ?? 0;
    } catch (_) {
      // The review is saved; only the thank-you line loses its number.
      return 0;
    }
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

  Future<void> setBookingStatus(String id, BookingStatus status) async {
    var write = _db.from('bookings').update({'status': status.name}).eq('id', id);
    if (status == BookingStatus.confirmed) write = write.eq('status','pending');
    await write.select('id').single();
  }

  /// The venue marks a confirmed guest as arrived. Returns the points the guest got.
  Future<int> bookingAttended(String id) async =>
      ((await _db.rpc('booking_attended', params: {'p_id': id})) as num).toInt();

  // ---------------------------------------------------------------- invites
  Future<({int joined, int rewarded, bool canEnter})> inviteStatus() async {
    final j = Map<String, dynamic>.from(await _db.rpc('invite_status') as Map);
    return (
      joined: (j['joined'] as num).toInt(),
      rewarded: (j['rewarded'] as num).toInt(),
      canEnter: j['can_enter'] == true
    );
  }

  Future<void> useInvite(String code) => _db.rpc('use_invite', params: {'p_code': code.trim().toUpperCase()});

  // ---------------------------------------------------------------- venue owners
  // ---------------------------------------------------------------- admin
  Future<Map<String,dynamic>> managementSummary() async=> Map<String,dynamic>.from(await _db.rpc('management_summary'));
  Future<String> adminAddPlace({
    required String name, required String area, required PlaceCategory category,
    required double lat, required double lng, required int price, required String phone,
  }) async {
    try {
      return await _db.rpc('admin_add_place', params: {
        'p_name': name, 'p_area': area, 'p_category': category.name,
        'p_lat': lat, 'p_lng': lng, 'p_price': price <= 0 ? null : price, 'p_phone': phone,
      }) as String;
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw StateError('duplicate venue');
      rethrow;
    }
  }

  Future<String> adminCreateOwner({required String name, required String email, required String placeId}) async {
    try {
      final result = await _db.functions.invoke('create-venue-owner',
          body: {'email': email, 'name': name, 'place_id': placeId});
      return result.data['code'] as String;
    } on FunctionException catch (e) {
      final data = e.details;
      if (data is Map && data['code'] is String) return data['code'] as String;
      rethrow;
    }
  }

  Future<FoundAccount?> adminFindAccount(String email) async {
    final rows = await _db.rpc('admin_find_user', params: {'p_email': email}) as List<dynamic>;
    return rows.isEmpty ? null : FoundAccount.fromJson(rows.first as Map<String, dynamic>);
  }

  Future<List<AdminMember>> adminMembers() async {
    final rows = await _db.rpc('admin_members') as List<dynamic>;
    return rows.map((r) => AdminMember.fromJson(r as Map<String, dynamic>)).toList();
  }

  Future<void> adminSetMember({required String userId, required String placeId, String role = 'owner'}) =>
      _db.rpc('admin_set_member', params: {'p_user': userId, 'p_place': placeId, 'p_role': role});

  Future<void> adminRemoveMember({required String userId, required String placeId}) =>
      _db.rpc('admin_remove_member', params: {'p_user': userId, 'p_place': placeId});

  Future<List<Membership>> myMemberships() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final rows = await _db.from('place_members').select('place_id, role, places!inner(name)')
        .eq('user_id', uid).eq('places.is_active', true);
    return rows.map(Membership.fromJson).toList();
  }

  /// Upcoming bookings for a venue, with each guest's display name. Last night's
  /// confirmed ones stay until marked, since late tables arrive after midnight.
  Future<List<(Booking, String)>> venueBookings(String placeId) async {
    final rows = await _db
        .from('bookings')
        .select('*, places(name)')
        .eq('place_id', placeId)
        .gte('booking_date', isoDate(baghdadNow().subtract(const Duration(days: 1))))
        .order('booking_date')
        .order('booking_time');
    final today = dateOnly(baghdadNow());
    final bookings = rows
        .map(Booking.fromJson)
        .where((b) => !b.date.isBefore(today) || (b.status == BookingStatus.confirmed && !b.attended))
        .toList();
    final names = <String, String>{};
    if (bookings.isNotEmpty) {
      final profiles = await _db.rpc('booking_guest_names', params: {'p_place': placeId}) as List;
      for (final p in profiles) {
        names[p['id'] as String] = p['display_name'] as String;
      }
    }
    return [for (final b in bookings) (b, names[b.userId] ?? tr('ضيف'))];
  }

  Future<void> updateVenue(
    String placeId, {
    List<VenuePhoto>? photos,
    String? phone,
    String? whatsapp,
    Map<int, (String, String)>? hours,
    Set<Amenity>? amenities,
    int? wifiMbps,
    int? pricePerPerson,
    String? name,
    String? area,
    PlaceCategory? category,
    String? typeLabel,
    int? priceLevel,
    List<String>? tags,
    List<Mood>? moods,
    double? lat,
    double? lng,
  }) async {
    final uploaded = <String>[];
    final urls = <String>[];
    try {
      for (final photo in photos ?? const <VenuePhoto>[]) {
        if (photo.url != null) {
          urls.add(photo.url!);
        } else {
          final path = await _upload(MediaUpload(bytes: photo.bytes!,
              fileName: 'venue_${urls.length}.png', contentType: 'image/png'));
          uploaded.add(path);
          urls.add(mediaUrl(path));
        }
      }
      await _db.from('places').update({
        if (photos != null) ...{
          'cover_url': urls.firstOrNull, 'gallery': urls, 'photo_count': urls.length,
        },
        if (phone != null) 'phone': phone.trim(),
        if (whatsapp != null) 'whatsapp': whatsapp.trim(),
        if (hours != null) 'hours': {for (final e in hours.entries) '${e.key}': [e.value.$1, e.value.$2]},
        if (amenities != null) 'amenities': [for (final a in amenities) a.name],
        if (wifiMbps != null) 'wifi_mbps': wifiMbps <= 0 ? null : wifiMbps,
        if (pricePerPerson != null) 'price_per_person': pricePerPerson <= 0 ? null : pricePerPerson,
        if (name != null && name.trim().isNotEmpty) 'name': name.replaceAll('\u200E', '').trim(),
        if (area != null && area.trim().isNotEmpty) 'area': area.trim(),
        if (category != null) 'category': category.name,
        if (typeLabel != null && typeLabel.trim().isNotEmpty) 'type_label': typeLabel.trim(),
        if (priceLevel != null) 'price_level': priceLevel <= 0 ? null : priceLevel.clamp(1, 3),
        if (tags != null) 'tags': [for (final t in tags) if (t.trim().isNotEmpty) t.trim()],
        if (moods != null) 'moods': [for (final m in moods) m.name],
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      }).eq('id', placeId).select('id').single();
    } catch (e) {
      // A lost response may hide a successful write. Only roll back definite failures.
      if (uploaded.isNotEmpty && (e is StorageException || e is PostgrestException)) {
        try { await _db.storage.from(AppConfig.mediaBucket).remove(uploaded); } catch (_) {}
      }
      rethrow;
    }
  }

  /// Admin only: feature a venue on the home page, or hide/show it in the app.
  Future<void> adminSetPlaceFlags(String placeId, {bool? featured, bool? active}) =>
      _db.rpc('admin_set_place_flags', params: {'p_place': placeId, 'p_featured': featured, 'p_active': active});

  // ---------------------------------------------------------------- menus
  Future<List<MenuItem>> menu(String placeId) async {
    final rows = await _db.from('menu_items').select().eq('place_id', placeId).eq('available', true).order('position');
    return rows.map(MenuItem.fromJson).toList();
  }

  Future<void> addMenuItem(String placeId, {required String section, required String name, int? price, String? description, bool popular = false}) =>
      _db.from('menu_items').insert({
        'place_id': placeId,
        'section': section.trim().isEmpty ? 'المنيو' : section.trim(),
        'name': name.trim(),
        'price': price,
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        'popular': popular,
        'position': DateTime.now().millisecondsSinceEpoch ~/ 1000 % 30000,
      });

  Future<void> updateMenuItem(String id, {required String section, required String name, int? price, String? description, bool popular = false}) =>
      _db.from('menu_items').update({
        'section': section.trim().isEmpty ? 'المنيو' : section.trim(),
        'name': name.trim(),
        'price': price,
        'description': _orNull(description),
        'popular': popular,
      }).eq('id', id).select('id').single();

  static String? _orNull(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

  Future<void> deleteMenuItem(String id) async {
    await _db.from('menu_items').delete().eq('id', id).select('id').single();
  }

  // ---------------------------------------------------------------- offers & codes
  Future<List<Offer>> offers({String? placeId}) async {
    var q = _db.from('offers').select().eq('active', true);
    if (placeId != null) q = q.eq('place_id', placeId);
    final rows = await q.order('created_at');
    final now = DateTime.now();
    return rows.map(Offer.fromJson).where((o) => o.endsAt == null || o.endsAt!.isAfter(now)).toList();
  }

  Future<void> addOffer(String placeId, {required String title, String? details, int minPoints = 0, int days = 30}) =>
      _db.from('offers').insert({
        'place_id': placeId,
        'title': title.trim(),
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
        'min_points': minPoints,
        'ends_at': DateTime.now().add(Duration(days: days)).toUtc().toIso8601String(),
      });

  /// [days] from now; left out, the offer keeps its end date.
  Future<void> updateOffer(String id, {required String title, String? details, int minPoints = 0, int? days}) =>
      _db.from('offers').update({
        'title': title.trim(),
        'details': _orNull(details),
        'min_points': minPoints,
        if (days != null) 'ends_at': DateTime.now().add(Duration(days: days)).toUtc().toIso8601String(),
      }).eq('id', id).select('id').single();

  Future<void> endOffer(String id) async {
    await _db.from('offers').update({'active': false}).eq('id', id).select('id').single();
  }

  /// A code for the cashier (reuses one that is still valid).
  Future<Redemption> claimOffer(String offerId) async {
    final row = await _db.rpc('claim_offer', params: {'p_offer_id': offerId});
    return Redemption.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<Redemption?> redemption(String id) async {
    final row = await _db.from('redemptions').select().eq('id', id).maybeSingle();
    return row == null ? null : Redemption.fromJson(row);
  }

  /// For the cashier: whose code it is and what for, before confirming.
  Future<Map<String, dynamic>> peekCode(String code) async =>
      Map<String, dynamic>.from(await _db.rpc('peek_code', params: {'p_code': code}) as Map);

  Future<Map<String, dynamic>> redeemCode(String code) async =>
      Map<String, dynamic>.from(await _db.rpc('redeem_code', params: {'p_code': code}) as Map);

  // ---------------------------------------------------------------- events
  /// Upcoming events from now (or from a few hours ago, for ones running now).
  Future<List<CityEvent>> upcomingEvents({String? placeId, int days = 14}) async {
    final from = DateTime.now().subtract(const Duration(hours: 3)).toUtc().toIso8601String();
    final to = DateTime.now().add(Duration(days: days)).toUtc().toIso8601String();
    var q = _db.from('events').select().gte('starts_at', from).lte('starts_at', to);
    if (placeId != null) q = q.eq('place_id', placeId);
    final rows = await q.order('starts_at');
    return rows.map(CityEvent.fromJson).toList();
  }

  Future<void> addEvent(String placeId, {required EventKind kind, required String title, String? details, required DateTime startsAt}) =>
      _db.from('events').insert({
        'place_id': placeId,
        'kind': kind.name,
        'title': title.trim(),
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
        'starts_at': startsAt.toUtc().toIso8601String(),
      });

  Future<void> updateEvent(String id, {required EventKind kind, required String title, String? details, required DateTime startsAt}) =>
      _db.from('events').update({
        'kind': kind.name,
        'title': title.trim(),
        'details': _orNull(details),
        'starts_at': startsAt.toUtc().toIso8601String(),
      }).eq('id', id).select('id').single();

  Future<void> deleteEvent(String id) async {
    await _db.from('events').delete().eq('id', id).select('id').single();
  }

  // ---------------------------------------------------------------- analytics & owner tools
  /// Fire-and-forget: a tap the venue sees in its monthly numbers.
  void logEvent(String placeId, String kind) {
    _db.from('place_events').insert({'place_id': placeId, 'kind': kind}).then((_) {}, onError: (_) {});
  }

  Future<PlaceStats> placeStats(String placeId) async {
    final j = await _db.rpc('place_stats', params: {'p_place_id': placeId, 'p_days': 30});
    return PlaceStats.fromJson(Map<String, dynamic>.from(j as Map));
  }

  Future<void> replyToReview(String reviewId, String body) =>
      _db.from('review_replies').upsert({'review_id': reviewId, 'body': body.trim()});

  // ---------------------------------------------------------------- friends & leaderboard
  Future<List<LeaderRow>> leaderboard() async {
    if (currentUser == null) return [];
    final rows = await _db.rpc('leaderboard_month') as List;
    return rows.map((r) => LeaderRow.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }

  Future<List<Friend>> following() async {
    if (currentUser == null) return [];
    final people = await _db.rpc('followed_profiles', params: const {}) as List;
    return people.map((p) => Friend.fromJson(Map<String, dynamic>.from(p as Map))).toList();
  }

  Future<Friend?> findByFriendCode(String code) async {
    final rows = await _db.rpc('friend_by_code', params: {'p_code': code.trim().toUpperCase()}) as List;
    return rows.isEmpty ? null : Friend.fromJson(Map<String, dynamic>.from(rows.first as Map));
  }

  Future<void> follow(String userId) => _db.from('follows').insert({'followee_id': userId});

  Future<void> unfollow(String userId) =>
      _db.from('follows').delete().eq('follower_id', currentUser!.id).eq('followee_id', userId);

  /// Latest reviews by the people you follow.
  Future<List<Review>> friendsFeed(List<String> friendIds) async {
    if (friendIds.isEmpty) return [];
    final rows = await _db.from('reviews').select(_reviewCols).inFilter('user_id', friendIds).order('created_at', ascending: false).limit(30);
    return rows.map(Review.fromJson).toList();
  }

  // ---------------------------------------------------------------- assistant
  /// Asks the `ask` Edge Function (Claude). Returns null when it is not set up,
  /// so the app can answer on its own.
  Future<({String reply, List<String> placeIds})?> askAssistant(String question, List<Map<String, dynamic>> places) async {
    try {
      final res = await _db.functions.invoke('ask', body: {'question': question, 'places': places});
      final data = res.data;
      if (data is! Map || data['reply'] is! String) return null;
      return (
        reply: data['reply'] as String,
        placeIds: ((data['place_ids'] as List?) ?? const []).map((e) => '$e').toList(),
      );
    } catch (_) {
      return null;
    }
  }
}

class VenuePhoto {
  const VenuePhoto.existing(String value) : url = value, bytes = null;
  const VenuePhoto.added(Uint8List data) : bytes = data, url = null;
  final String? url;
  final Uint8List? bytes;
}

class MediaUpload {
  const MediaUpload({required this.bytes, required this.fileName, required this.contentType});
  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

/// Turns Supabase / network errors into a short Arabic message.
String friendlyError(Object e) {
 if(e is PostgrestException && e.message.contains('posting_disabled')) return tr('النشر موقوف لحسابك. تواصل ويانا.');
 if(e is PostgrestException && e.message.contains('content_rejected')) return tr('عدّل الكلمات المسيئة أو الروابط المتكررة وحاول مرة ثانية.');

  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return tr('الإيميل أو الرمز غلط');
    if (m.contains('already registered')) return tr('هذا الإيميل مسجّل من قبل');
    if (m.contains('email not confirmed')) return tr('أكّد إيميلك أول، دز لك رابط');
    if (m.contains('not authorized')) return tr('ما گدرنا ندزلك إيميل التأكيد هسة. جرّب بعد شوية');
    if (m.contains('rate limit') || m.contains('too many')) return tr('محاولات كثيرة، جرّب بعد شوية');
    if (m.contains('email') && m.contains('invalid')) return tr('الإيميل مو صحيح، اكتب إيميلك الحقيقي');
    if (m.contains('provider is not enabled') || m.contains('unsupported provider')) {
      return tr('الدخول بهالطريقة مو مفعّل بعد، استخدم الإيميل');
    }
    if (m.contains('password')) return tr('الرمز لازم يكون 6 أحرف على الأقل');
    return isEn ? 'Could not complete sign-in. Try again.' : 'ما گدرنا نكمّل تسجيل الدخول. جرّب مرة ثانية.';
  }
  if (e is PostgrestException) {
    if (e.code == '23505') return tr('سويتها من قبل');
    if (e.code == 'P0001') return tr(e.message); // our own database messages, in Arabic
    if (e.code == '42501') return tr('ما عندك صلاحية لهالعملية');
    return tr('صار خطأ بالسيرفر، جرّب مرة ثانية');
  }
  if (e is StorageException) return trf('ما گدرنا نرفع الملف: {0}', [(e.message)]);
  return tr('تأكد من الإنترنت وجرّب مرة ثانية');
}
