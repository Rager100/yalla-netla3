import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/models/models.dart';

/// App-wide state: the signed-in user, their profile and favorites, and the
/// cached list of places. Screen-specific data (trips, bookings…) is loaded by
/// each screen directly from [Repository].
class AppState extends ChangeNotifier {
  AppState(this.repo) {
    var viewer = repo.currentUser?.id;
    _authSub = repo.authChanges.listen((data) {
      final id = repo.currentUser?.id;
      if (id != viewer) {
        _recent.clear();
        viewer = id;
      }
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.signedOut ||
          data.event == AuthChangeEvent.userUpdated ||
          data.event == AuthChangeEvent.initialSession) {
        _loadUserData();
      }
    });
    loadPlaces();
  }

  final Repository repo;
  StreamSubscription<AuthState>? _authSub;

  // Session-only history. Keep only IDs so refreshed places replace stale ratings.
  final _recent = <String>[];
  List<Place> get recentPlaces => _recent.map(placeById).whereType<Place>().toList();
  void recordVisit(String id) {
    _recent.remove(id);
    _recent.insert(0, id);
    if (_recent.length > 10) _recent.removeLast();
    notifyListeners();
  }

  List<Place> places = [];
  bool placesLoading = true;
  String? placesError;

  /// Live offers and the next two weeks of events, refreshed with the places.
  List<Offer> offers = [];
  List<CityEvent> events = [];

  Profile? profile;
  Set<String> favorites = {};
  List<Membership> memberships = [];

  bool get signedIn => repo.currentUser != null;

  Place? placeById(String id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> loadPlaces() async {
    placesLoading = true;
    placesError = null;
    notifyListeners();
    try {
      places = await repo.places();
    } catch (e) {
      placesError = friendlyError(e);
    }
    placesLoading = false;
    notifyListeners();
    await _loadExtras();
  }

  /// Offers and events: nice to have, so a failure here stays quiet.
  Future<void> _loadExtras() async {
    try {
      final r = await Future.wait([repo.offers(), repo.upcomingEvents()]);
      offers = r[0] as List<Offer>;
      events = r[1] as List<CityEvent>;
      notifyListeners();
    } catch (_) {}
  }

  List<Offer> offersFor(String placeId) => offers.where((o) => o.placeId == placeId).toList();
  List<CityEvent> eventsFor(String placeId) => events.where((e) => e.placeId == placeId).toList();

  Future<void> _loadUserData() async {
    if (!signedIn) {
      profile = null;
      favorites = {};
      memberships = [];
      notifyListeners();
      return;
    }
    try {
      final results = await Future.wait([repo.myProfile(), repo.favorites(), repo.myMemberships()]);
      profile = results[0] as Profile?;
      favorites = results[1] as Set<String>;
      memberships = results[2] as List<Membership>;
    } catch (_) {
      // keep whatever we had; screens show their own errors
    }
    notifyListeners();
  }

  /// Refresh points/name after an action that changes them.
  Future<void> refreshProfile() async {
    if (!signedIn) return;
    try {
      profile = await repo.myProfile();
      notifyListeners();
    } catch (_) {}
  }

  /// Re-reads which places this account owns or works at (after the admin page changes it).
  Future<void> refreshMemberships() async {
    if (!signedIn) return;
    try {
      memberships = await repo.myMemberships();
      notifyListeners();
    } catch (_) {}
  }

  /// Optimistic toggle; rolls back if the request fails. Throws for the UI to report.
  Future<bool> toggleFavorite(String placeId) async {
    final wasFav = favorites.contains(placeId);
    favorites = {...favorites}..toggle(placeId);
    notifyListeners();
    try {
      wasFav ? await repo.removeFavorite(placeId) : await repo.addFavorite(placeId);
      return !wasFav;
    } catch (e) {
      favorites = {...favorites}..toggle(placeId);
      notifyListeners();
      rethrow;
    }
  }

  /// Re-reads the places so ratings reflect a newly posted review.
  Future<void> refreshPlaces() async {
    try {
      places = await repo.places();
      notifyListeners();
    } catch (_) {}
    await _loadExtras();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

extension on Set<String> {
  void toggle(String v) => contains(v) ? remove(v) : add(v);
}
