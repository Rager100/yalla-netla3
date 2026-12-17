import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User, AuthState;
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';

class _Feed extends Fake implements Repository {
  int requests = 0;
  var response = Completer<List<Place>>();
  @override
  User? get currentUser => null;
  @override
  Stream<AuthState> get authChanges => const Stream.empty();
  @override
  Future<List<Place>> places() {
    requests++;
    return response.future;
  }

  @override
  Future<List<Offer>> offers({String? placeId}) async => [];
  @override
  Future<List<CityEvent>> upcomingEvents({String? placeId, int days = 14}) async => [];
}

void main() {
  test('Refresh shares requests and keeps the last feed when offline', () async {
    final repo = _Feed();
    final state = AppState(repo);
    addTearDown(state.dispose);
    final original = Place.fromJson(
        {'id': '1', 'name': 'Garden', 'area': 'Baghdad', 'category': 'cafe', 'type_label': 'Cafe'});
    repo.response.complete([original]);
    await state.loadPlaces();
    expect(repo.requests, 1);
    expect(state.places.single, original);
    repo.response = Completer();
    final pending = state.loadPlaces();
    expect(state.loadPlaces(), same(pending));
    expect(state.placesLoading, isFalse);
    expect(state.places.single, original);
    repo.response.completeError(Exception('offline'));
    await pending;
    expect(repo.requests, 2);
    expect(state.places.single, original);
    expect(state.placesError, isNotNull);
    repo.response = Completer()..complete([]);
    await state.loadPlaces();
    expect(state.places, isEmpty);
    expect(state.placesError, isNull);
  });
}
