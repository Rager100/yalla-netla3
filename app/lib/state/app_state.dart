import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/l10n/copy.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/models/models.dart';

/// App-wide state: the signed-in user, their profile and favorites, and the
/// cached list of places. Screen-specific data (trips, bookings…) is loaded by
/// each screen directly from [Repository].
class AppState extends ChangeNotifier {
  AppState(this.repo) {
    _viewerId = repo.currentUser?.id;
    _authSub = repo.authChanges.listen((data) {
      final id = repo.currentUser?.id;
      final changed = id != _viewerId;
      if (changed) {
        _viewerId = id;
        _session++;
        profile = null;
        profileError = null;
        memberships = [];
        _tour = false;
        favorites = {};
        _favoriteWrites.clear();
        _changedDuringRead = null;
        // A private venue and its offers must not survive a switch to another account.
        places = [];
        offers = [];
        events = [];
        placesLoading = true;
        placesError = null;
        unawaited(refreshPlaces());
        _recent.clear();
        _history.value++;
        notifyListeners();
      }
      if (changed ||
          data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.signedOut ||
          data.event == AuthChangeEvent.userUpdated ||
          data.event == AuthChangeEvent.initialSession) {
        _loadUserData();
      }
    },onError:(Object error){if(!_disposed){profileError=friendlyError(error);notifyListeners();}});
    loadPlaces();
  }

  final Repository repo;
  StreamSubscription<AuthState>? _authSub;

  // Session-only history. Keep only IDs so refreshed places replace stale ratings.
  final _recent = <String>[];
  // A visit only affects the history strip, not the map or a page being pushed.
  final _history = ValueNotifier<int>(0);
  Listenable get recentChanges => _history;
  List<Place> get recentPlaces => _recent.map(placeById).whereType<Place>().toList();
  void recordVisit(String id) {
    if (_recent.firstOrNull == id) return;
    _recent.remove(id);
    _recent.insert(0, id);
    if (_recent.length > 10) _recent.removeLast();
    _history.value++;
  }

  Map<String,dynamic> homeSettings = const {};
  int _settingsRevision = 0;

  void _useSettings(Map<String, dynamic> next) {
    homeSettings = next;
    final texts = next['texts'];
    copyOverrides = texts is Map ? texts : const {};
  }

  /// The settings as the server has them now. Every edit form starts from these, so it
  /// never saves over something it did not show.
  Future<void> reloadSettings() async {
    final next = await repo.homeSettings();
    if (_disposed) return;
    _settingsRevision++;
    _useSettings(next);
    notifyListeners();
  }

  /// Changes the saved settings (home sections, page texts). Starts from what is on
  /// the server now, so a change made meanwhile in the web panel is not lost.
  Future<void> saveSettings(void Function(Map<String, dynamic> settings) change) async {
    final next = jsonDecode(jsonEncode(await repo.homeSettings())) as Map<String, dynamic>;
    change(next);
    await repo.saveSettings(next);
    if (_disposed) return;
    _settingsRevision++;
    _useSettings(next);
    notifyListeners();
  }

  // ── Edit mode: the app's owner walks through the app as a guest does, with
  // edit buttons in place. Never on for anyone else; the database checks too.
  bool _tour = false, _edit = true;
  bool get touring => _tour && profile?.isAdmin == true;
  bool get editing => touring && _edit;
  void setTour({bool? on, bool? edit}) {
    _tour = on ?? _tour;
    _edit = edit ?? (on == true ? true : _edit);
    if (on == true) reloadSettings().ignore();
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

  int _bookingRevision = 0;
  int get bookingRevision => _bookingRevision;
  void bookingsChanged() {
    if (_disposed) return;
    _bookingRevision++;
    notifyListeners();
  }

  bool get signedIn => repo.currentUser != null;

  Place? placeById(String id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void>? _loading;
  bool _disposed = false;

  Future<void> loadPlaces() => _loading ??= _fetchPlaces().whenComplete(() => _loading = null);

  Future<void> _fetchPlaces() async {
    final session = _session;
    final revision = _settingsRevision;
    final initial = places.isEmpty;
    if (initial) {
      placesLoading = true;
      placesError = null;
      notifyListeners();
    }
    // Fetch independently, keeping the last usable feed during a refresh.
    // The layout applies itself when it arrives, so a slow one holds nothing else back.
    final settings = Future.sync(repo.homeSettings).timeout(const Duration(seconds: 20)).then<void>((layout) {
      if (!_current(session) || revision != _settingsRevision) return;
      _useSettings(layout);
      notifyListeners();
    }, onError: (Object _) {});
    final deals = repo.offers().catchError((Object _) => offers);
    final calendar = repo.upcomingEvents().catchError((Object _) => events);
    try {
      final next = await repo.places();
      if (!_current(session)) return;
      places = next;
      placesError = null;
    } catch (e) {
      if (!_current(session)) return;
      placesError = friendlyError(e);
    }
    if (_disposed) return;
    placesLoading = false;
    if (initial) notifyListeners();
    final nextOffers = await deals;
    final nextEvents = await calendar;
    if (!_current(session)) return;
    offers = nextOffers;
    events = nextEvents;
    notifyListeners();
    await settings;
  }

  List<Offer> offersFor(String placeId) => offers.where((o) => o.placeId == placeId).toList();
  List<CityEvent> eventsFor(String placeId) => events.where((e) => e.placeId == placeId).toList();

  String? _viewerId;
  String? get viewerId => _viewerId;
  String? profileError;
  int _session = 0, _profileRequest = 0, _membershipRequest = 0, _favoriteVersion = 0;
  final _favoriteWrites = <String>{};
  Set<String>? _changedDuringRead;

  bool _current(int session) => !_disposed && session == _session && repo.currentUser?.id == _viewerId;

  Future<void> _loadUserData() async {
    if (!signedIn) return;
    // A failed request must not discard two other successful requests.
    await Future.wait([refreshProfile(), refreshMemberships(), _loadFavorites()]);
  }

  Future<void> _loadFavorites() async {
    final session = _session;
    final version = ++_favoriteVersion;
    final edited = _changedDuringRead = {..._favoriteWrites};
    try {
      final saved = await repo.favorites();
      if (!_current(session) || version != _favoriteVersion) return;
      // Merge edits made while the server was returning the initial list.
      favorites = {...saved.difference(edited), ...favorites.intersection(edited)};
      notifyListeners();
    } catch (_) {
      // Keep this account's last known list when offline.
    } finally {
      if (identical(_changedDuringRead, edited)) _changedDuringRead = null;
    }
  }

  Future<void> refreshProfile() async {
    if (!signedIn) return;
    final session = _session;
    final request = ++_profileRequest;
    try {
      final result = await repo.myProfile();
      if (!_current(session) || request != _profileRequest) return;
      if (result == null || result.id != _viewerId) throw StateError('Missing profile');
      profile = result;
      profileError = null;
    } catch (error) {
      if (!_current(session) || request != _profileRequest) return;
      profileError = friendlyError(error);
    }
    notifyListeners();
  }

  Future<void> refreshMemberships() async {
    if (!signedIn) return;
    final session = _session;
    final request = ++_membershipRequest;
    try {
      final result = await repo.myMemberships();
      if (!_current(session) || request != _membershipRequest) return;
      memberships = result;
      notifyListeners();
    } catch (_) {
      // Only retain memberships for the current account.
    }
  }

  Future<bool> toggleFavorite(String placeId) async {
    if (!signedIn || !_favoriteWrites.add(placeId)) return favorites.contains(placeId);
    final session = _session;
    _changedDuringRead?.add(placeId);
    final wasFav = favorites.contains(placeId);
    favorites = {...favorites}..toggle(placeId);
    notifyListeners();
    try {
      wasFav ? await repo.removeFavorite(placeId) : await repo.addFavorite(placeId);
      return !wasFav;
    } catch (e) {
      if (_current(session)) {
        favorites = {...favorites}..toggle(placeId);
        notifyListeners();
      }
      rethrow;
    } finally {
      if (_current(session)) _favoriteWrites.remove(placeId);
    }
  }

  /// Re-reads the places so ratings reflect a newly posted review.
  Future<void> refreshPlaces() async {
    // Writes may have completed while an earlier request was in flight.
    if (_loading != null) await _loading;
    if (!_disposed) await loadPlaces();
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _history.dispose();
    super.dispose();
  }
}

extension on Set<String> {
  void toggle(String v) => contains(v) ? remove(v) : add(v);
}
