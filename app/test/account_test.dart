import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, AuthChangeEvent, User, AuthException;
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/screens/auth/auth_screen.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';

class _Accounts extends Fake implements Repository {
  final events = StreamController<AuthState>.broadcast(sync: true);
  @override
  User? currentUser;
  @override
  Stream<AuthState> get authChanges => events.stream;
  void change(String? id) {
    currentUser = id == null
        ? null
        : User(
            id: id,
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: '2026-12-10T00:00:00Z');
    events.add(AuthState(id == null ? AuthChangeEvent.signedOut : AuthChangeEvent.signedIn, null));
  }

  final old = Completer<Profile?>();
  final write = Completer<void>();
  @override
  Future<Map<String,dynamic>> homeSettings() async => {};
  bool failContacts = false;
  bool failProfile = false;
  @override
  Future<Profile?> myProfile() async {
    if (failProfile) throw StateError('offline');
    if (currentUser!.id == 'old') return old.future;
    return profileFor(currentUser!.id);
  }

  @override
  Future<List<Membership>> myMemberships() async {
    if (failContacts) throw StateError('offline');
    return [Membership(placeId: currentUser!.id, placeName: 'Venue', role: 'staff')];
  }

  @override
  Future<Set<String>> favorites() async => initialFavorites?.future ?? {currentUser!.id};
  Completer<Set<String>>? initialFavorites;
  @override
  Future<void> addFavorite(String placeId) => write.future;
  Completer<List<Place>>? delayedPlaces;
  @override
  Future<List<Place>> places() async => delayedPlaces?.future ?? [];
  @override
  Future<List<Offer>> offers({String? placeId}) async => [];
  @override
  Future<List<CityEvent>> upcomingEvents({String? placeId, int days = 14}) async => [];
  int submissions = 0;
  String? normalizedEmail, displayName, resent;
  late final registered = Completer<bool>();
  @override
  Future<bool> signUp(String email, String password, String name) {
    submissions++;
    normalizedEmail = email;
    displayName = name;
    return registered.future;
  }

  @override
  Future<void> resendConfirmation(String email) async {
    resent = email;
  }

  @override
  Future<void> signIn(String email, String password) async {
    if (email.startsWith('pending')) {
      throw const AuthException('Email not confirmed', code: 'email_not_confirmed');
    }
    change('new');
  }
}

Profile profileFor(String id) =>
    Profile(id: id, displayName: id, points: 0, notifications: true, createdAt: DateTime(2026));

void main() {
  late _Accounts repo;
  late AppState state;
  setUp(() {
    repo = _Accounts();
    state = AppState(repo);
  });
  tearDown(() async {
    state.dispose();
    await repo.events.close();
  });
  Future<void> settle() => Future<void>.delayed(Duration.zero);
  test('An old venue response cannot populate another account after sign out', () async {
    await settle();
    final response = repo.delayedPlaces = Completer<List<Place>>();
    repo.change('private');
    await settle();
    repo.delayedPlaces = null;
    repo.change(null);
    response.complete([
      Place.fromJson({
        'id': 'private',
        'name': 'Private venue',
        'area': 'Baghdad',
        'category': 'cafe',
        'type_label': 'Cafe'
      })
    ]);
    await settle();
    expect(state.places, isEmpty);
    expect(state.placesLoading, isFalse);
    expect(state.memberships, isEmpty);
  });
  test('Switching accounts clears cached data and rejects late profile results', () async {
    repo.change('old');
    await settle();
    state.recordVisit('old');
    expect(state.memberships.single.placeId, 'old');
    repo.change('new');
    expect(state.memberships, isEmpty);
    expect(state.favorites, isEmpty);
    expect(state.profile, isNull);
    await settle();
    repo.old.complete(profileFor('old'));
    await settle();
    expect(state.profile!.id, 'new');
    expect(state.memberships.single.placeId, 'new');
    expect(state.favorites, {'new'});
    repo.change(null);
    expect(state.profile, isNull);
    expect(state.memberships, isEmpty);
    expect(state.favorites, isEmpty);
    expect(state.signedIn, false);
  });
  test('A failed membership request does not discard the profile or favorites', () async {
    repo.failContacts = true;
    repo.change('new');
    await settle();
    expect(state.profile!.id, 'new');
    expect(state.favorites, {'new'});
    expect(state.memberships, isEmpty);
  });
  test('An offline profile can be retried without signing out', () async {
    repo.failProfile = true;
    repo.change('new');
    await settle();
    expect(state.profileError, isNotNull);
    repo.failProfile = false;
    await state.refreshProfile();
    expect(state.profileError, isNull);
    expect(state.profile!.id, 'new');
  });
  test('A failed optimistic write cannot roll back into the next account', () async {
    repo.change('one');
    await settle();
    final op = state.toggleFavorite('garden');
    expect(state.favorites, contains('garden'));
    repo.change('two');
    await settle();
    repo.write.completeError(StateError('offline'));
    await expectLater(op, throwsStateError);
    expect(state.favorites, {'two'});
  });
  test('Saving before the first favorites response keeps the older list too', () async {
    final initial = repo.initialFavorites = Completer<Set<String>>();
    repo.change('one');
    final op = state.toggleFavorite('garden');
    repo.write.complete();
    await op;
    initial.complete({'cafe'});
    await settle();
    expect(state.favorites, {'garden', 'cafe'});
  });
  test('A repeated visit does not rebuild the page or map', () async {
    await state.loadPlaces();
    int full = 0, history = 0;
    state.addListener(() => full++);
    state.recentChanges.addListener(() => history++);
    state.recordVisit('garden');
    state.recordVisit('garden');
    expect(full, 0);
    expect(history, 1);
  });

  Future<void> show(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 930);
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('Home'))),
      GoRoute(
          path: '/auth',
          pageBuilder: (_, s) => AppPage(key: s.pageKey, fullscreenDialog: true, child: const AuthScreen())),
    ]);
    addTearDown(router.dispose);
    await tester
        .pumpWidget(Provider<Repository>.value(value: repo, child: MaterialApp.router(routerConfig: router)));
    router.push('/auth');
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester t, String key, String value) async {
    final f = find.byKey(ValueKey(key));
    await t.ensureVisible(f);
    await t.enterText(f, value);
  }

  Future<void> submit(WidgetTester t) async {
    final f = find.byType(FilledButton).last;
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pump();
  }

  Future<void> register(WidgetTester t) async {
    await show(t);
    await t.tap(find.text('حساب جديد'));
    await t.pumpAndSettle();
    await fill(t, 'signup-name', '  Sam  ');
    await fill(t, 'account-email', ' Test@Example.com ');
    await fill(t, 'signup-password', 'test-value');
    await fill(t, 'confirm-password', 'test-value');
  }

  testWidgets('iOS only offers Apple login when configured', (t) async {
    await show(t);
    expect(find.byIcon(Icons.apple),
        const bool.fromEnvironment('ENABLE_APPLE_SIGN_IN') ? findsOneWidget : findsNothing);
    expect(find.byKey(const ValueKey('signin-password')), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Invalid signup never reaches the backend', (t) async {
    await register(t);
    await fill(t, 'account-email', 'a@@example.com');
    await fill(t, 'signup-name', '  ');
    await fill(t, 'signup-password', 'abc');
    await submit(t);
    await t.pumpAndSettle();
    expect(find.text('الرمزين مو نفس الشي'), findsOneWidget);
    expect(find.text('الإيميل مو صحيح'), findsOneWidget);
    expect(find.text('اكتب اسمك'), findsOneWidget);
    expect(repo.submissions, 0);
  });
  testWidgets('Signup waits for one request, clears secret and resends to the intended address', (t) async {
    await register(t);
    await submit(t);
    await submit(t);
    expect(repo.submissions, 1);
    expect(repo.normalizedEmail, 'test@example.com');
    expect(repo.displayName, 'Sam');
    repo.registered.complete(false);
    await t.pumpAndSettle();
    expect(t.widget<TextFormField>(find.byKey(const ValueKey('signin-password'))).controller!.text, isEmpty);
    await t.tap(find.text('إعادة إرسال رابط التأكيد'));
    await t.pump();
    expect(repo.resent, 'test@example.com');
    await fill(t, 'account-email', 'new@example.com');
    await t.pump();
    expect(find.text('إعادة إرسال رابط التأكيد'), findsNothing);
  });
  testWidgets('Immediate signup returns to previous page', (t) async {
    await register(t);
    repo.registered.complete(true);
    await submit(t);
    await t.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });
  testWidgets('Unconfirmed login offers resend then confirmed login closes', (t) async {
    await show(t);
    await fill(t, 'account-email', 'pending@example.com');
    await fill(t, 'signin-password', 'test-value');
    await submit(t);
    await t.pumpAndSettle();
    expect(find.text('إعادة إرسال رابط التأكيد'), findsOneWidget);
    await fill(t, 'account-email', 'other@example.com');
    await submit(t);
    await t.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(state.signedIn, true);
  });
}
