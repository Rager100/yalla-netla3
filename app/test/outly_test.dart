import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart' show Tappable;
import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import 'package:yalla_netla3/screens/owner/redeem_screen.dart';
import 'package:yalla_netla3/screens/venue/venue_photos.dart';
import 'dart:convert';
import 'package:yalla_netla3/screens/owner/owner_screen.dart';
import 'package:yalla_netla3/screens/admin/dashboard.dart';
import 'package:go_router/go_router.dart';
import 'package:yalla_netla3/l10n/copy.dart';
import 'package:yalla_netla3/screens/admin/edit_mode.dart';
import 'package:yalla_netla3/main.dart' show NavShell;
import 'package:yalla_netla3/screens/user/rewards_screen.dart';
import 'package:yalla_netla3/screens/user/account_screen.dart';
import 'package:yalla_netla3/screens/user/explore_screen.dart';
import 'package:yalla_netla3/widgets/member_card.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/screens/user/account_pages.dart';
import 'package:yalla_netla3/screens/user/ask_screen.dart';
import 'package:yalla_netla3/screens/user/map_screen.dart';
import 'package:yalla_netla3/screens/user/place_screen.dart';
import 'package:yalla_netla3/screens/user/search_screen.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart' show PlaceImage;

class _Repo extends Fake implements Repository {
  @override
  Future<PlaceStats> placeStats(String placeId) async => PlaceStats.fromJson({
        'views': 240,
        'bookings': 13,
        'redemptions': 4,
        'by_weekday': {'1': 4}
      });
  @override
  Future<List<(Booking, String)>> venueBookings(String placeId) async => [];
  @override
  Future<List<Trip>> trips() async => [];
  @override
  Future<List<Review>> myReviews() async => [];
  @override
  Future<List<Booking>> myBookings() async => [];
  @override
  Future<List<Friend>> following() async => [];
  @override
  void logEvent(String placeId, String kind) {}
  @override
  Future<List<Review>> reviewsFor(String placeId, {int limit = 20}) async => [];
  @override
  Future<List<MenuItem>> menu(String placeId) async => [];
  @override
  Future<List<PointsEntry>> pointsHistory() async => [];
}

class _State extends ChangeNotifier implements AppState {
  @override
  bool touring = false;
  @override
  bool editing = false;
  @override
  Map<String, dynamic> homeSettings = {};
  @override
  int get bookingRevision => 0;
  @override
  void recordVisit(String id) {}
  @override
  final recentChanges = ChangeNotifier();
  @override
  List<Place> get recentPlaces => places;
  @override
  Future<void> loadPlaces() async {}
  @override
  String? get placesError => null;
  @override
  List<Membership> get memberships => const [Membership(placeId: '1', placeName: 'The Grill', role: 'owner')];
  @override
  List<CityEvent> get events => [
        CityEvent(
            id: 'e',
            placeId: '1',
            kind: EventKind.music,
            title: 'ليلة عود',
            startsAt: DateTime(2027, 1, 18, 20))
      ];
  @override
  bool get signedIn => true;
  @override
  String get viewerId => '1';
  @override
  String? get profileError => null;
  @override
  bool get placesLoading => false;
  @override
  Profile get profile =>
      Profile(id: '1', displayName: 'Dana', points: 350, notifications: true, createdAt: DateTime(2025));
  @override
  Set<String> get favorites => {};
  @override
  List<Place> get places => [
        const Place(
            id: '1',
            name: 'The Grill',
            lat: 33.31,
            lng: 44.36,
            area: 'Baghdad',
            category: PlaceCategory.restaurant,
            typeLabel: 'Steakhouse',
            priceLevel: 2,
            rating: 4.9,
            reviewCount: 320,
            color: Colors.orange,
            hours: {1: ('11:00', '23:00')})
      ];
  @override
  Place? placeById(String id) => places.where((p) => p.id == id).firstOrNull;
  @override
  List<Offer> get offers => const [Offer(id: 'id', placeId: '1', title: 'Coffee & cake')];
  @override
  List<Offer> offersFor(String placeId) => [];
  @override
  List<CityEvent> eventsFor(String placeId) => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Codes extends _Repo {
  int confirmed = 0;
  @override
  Future<Map<String, dynamic>> peekCode(String code) async =>
      {'place_id': '1', 'customer': 'Guest', 'offer': 'Coffee', 'expired': code == 'EXPIRE'};
  @override
  Future<Map<String, dynamic>> redeemCode(String code) {
    confirmed++;
    return peekCode(code);
  }
}

class _WorkspaceState extends _State {
  List<Place> extra = [];
  @override
  List<Place> get places => [...super.places, ...extra];
  int revision = 0;
  @override
  int get bookingRevision => revision;
  @override
  void bookingsChanged() {
    revision++;
    notifyListeners();
  }

  bool admin = false;
  String? role;
  @override
  Profile get profile => Profile(
      id: '1',
      displayName: 'Dana',
      points: 350,
      notifications: true,
      createdAt: DateTime(2025),
      isAdmin: admin);
  @override
  List<Membership> get memberships =>
      [if (role != null) Membership(placeId: '1', placeName: 'The Grill', role: role!)];
  void edit(bool on) {
    touring = editing = on;
    notifyListeners();
  }

  @override
  void setTour({bool? on, bool? edit}) {
    touring = on ?? touring;
    editing = touring && (edit ?? true);
    notifyListeners();
  }

  @override
  Future<void> reloadSettings() async {}
  @override
  Future<void> saveSettings(void Function(Map<String, dynamic>) change) async {
    final next = jsonDecode(jsonEncode(homeSettings)) as Map<String, dynamic>;
    change(next);
    homeSettings = next;
    copyOverrides = next['texts'] as Map? ?? const {};
    notifyListeners();
  }

  void change({bool isAdmin = false, String? venueRole}) {
    admin = isAdmin;
    role = venueRole;
    notifyListeners();
  }
}

class _WorkspaceRepo extends _Repo {
  List<Booking> bookings = [];
  @override
  Future<List<Booking>> myBookings() async => bookings;
  @override
  Future<List<(Booking, String)>> venueBookings(String placeId) async => [for (final b in bookings) (b, 'Sara')];
  final arrived = <String>[];
  @override
  Future<int> bookingAttended(String id) async {
    arrived.add(id);
    return Points.booking;
  }

  bool newMember = true;
  final invites = <String>[];
  @override
  Future<({int joined, int rewarded, bool canEnter})> inviteStatus() async =>
      (joined: 3, rewarded: 2, canEnter: newMember);
  @override
  Future<void> useInvite(String code) async {
    if (code == 'WRONG1') throw const PostgrestException(message: 'ما لگينا أحد بهالكود', code: 'P0001');
    invites.add(code);
  }

  int summaries = 0;
  int insights = 0;
  @override
  Future<Map<String, dynamic>> managementSummary() async {
    summaries++;
    return {'urgent': 0, 'users': 4, 'places': 1};
  }

  @override
  Future<PlaceStats> placeStats(String placeId) {
    insights++;
    return super.placeStats(placeId);
  }
}

void main() {
  test('A listing needs explicit eligibility to accept a booking', () {
    final row = <String, dynamic>{
      'id': '1',
      'name': 'The Grill',
      'area': 'Baghdad',
      'category': 'restaurant',
      'type_label': 'Steakhouse'
    };
    expect(Place.fromJson(row).acceptsBookings, isFalse);
    expect(Place.fromJson({...row, 'accepts_bookings': true}).acceptsBookings, isTrue);
  });

  test('Discovery uses manual positions, then featured and ratings', () {
    Place venue(String id, {int? position, bool featured = false, double rating = 1}) => Place.fromJson({
          'id': id,
          'name': id,
          'area': 'Baghdad',
          'type_label': 'Coffee',
          'category': 'cafe',
          'sort_order': position,
          'featured': featured,
          'rating': rating
        });
    final places = [
      venue('regular'),
      venue('high', rating: 5),
      venue('next', position: 2),
      venue('featured', featured: true),
      venue('first', position: 1)
    ]..sort(homeVenueOrder);
    expect(places.map((p) => p.id), ['first', 'next', 'featured', 'high', 'regular']);
    final pharmacy = Place.fromJson(const {
      'id': 'a-pharmacy',
      'name': 'Pharmacy',
      'area': 'Baghdad',
      'type_label': 'Pharmacy',
      'category': 'health_beauty',
      'rating': 1
    });
    expect(goingOut(pharmacy), isFalse);
    expect(homeVenueOrder(pharmacy, venue('regular')), greaterThan(0));
  });

  test('Home preserves order and hides disabled and duplicate sections', () {
    final home = HomeLayout({
      'sections': [
        {'id': 'custom-A', 'columns': 3, 'title': 'Weekend'},
        {'id': 'ask', 'visible': false},
        {'id': 'ask'},
        {'id': 'plans', 'title': 'Tonight'},
        {'id': 'custom-A'}
      ]
    });
    expect(home.rows.first.columns, 3);
    expect(home.rows.first.title, 'Weekend');
    expect(home.rows[1].id, 'plans');
    expect(home.rows.where((r) => r.id == 'ask'), isEmpty);
    expect(home.rows.where((r) => r.id == 'custom-A'), hasLength(1));
  });
  group('Workspaces', () {
    late _WorkspaceState app;
    late _WorkspaceRepo repo;
    setUp(() {
      language.value = AppLanguage.en;
      app = _WorkspaceState();
      repo = _WorkspaceRepo();
    });
    tearDown(() => language.value = AppLanguage.ar);

    Future<void> show(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(390, 1320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(providers: [
        Provider<Repository>.value(value: repo),
        ChangeNotifierProvider<AppState>.value(value: app),
      ], child: MaterialApp(theme: buildTheme(), home: home)));
      await tester.pumpAndSettle();
    }

    testWidgets('A photo that fills its card renders', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Center(
            child: SizedBox(
                width: 300,
                child: PlaceImage(url: 'https://example.com/a.jpg', width: double.infinity, height: 150)))));
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('Upcoming count follows booking changes without reopening account', (tester) async {
      await show(tester, const AccountScreen());
      final count = find.descendant(
          of: find.ancestor(of: find.text('Upcoming'), matching: find.byType(InkWell)).first,
          matching: find.text('1'));
      expect(count, findsNothing);
      repo.bookings = [
        Booking(
            id: 'b',
            placeId: '1',
            userId: '1',
            date: DateTime(2100),
            time: '12:00',
            people: 2,
            status: BookingStatus.pending)
      ];
      app.bookingsChanged();
      await tester.pumpAndSettle();
      expect(count, findsOneWidget);
      repo.bookings = [];
      app.bookingsChanged();
      await tester.pumpAndSettle();
      expect(count, findsNothing);
    });

    testWidgets('A venue marks today’s confirmed guest as arrived, and only that one', (tester) async {
      Booking row(String id, DateTime date, BookingStatus status, {bool attended = false}) => Booking(
          id: id, placeId: '1', userId: id, date: date, time: '20:00', people: 2, status: status, attended: attended);
      final today = dateOnly(baghdadNow());
      repo.bookings = [
        row('today', today, BookingStatus.confirmed),
        row('done', today, BookingStatus.confirmed, attended: true),
        row('waiting', today, BookingStatus.pending),
        row('later', today.add(const Duration(days: 2)), BookingStatus.confirmed),
      ];
      app.role = 'owner';
      await show(tester, const OwnerScreen());
      await tester.tap(find.descendant(of: find.byType(PinnedHeaderSliver), matching: find.text('Bookings')));
      await tester.pumpAndSettle();
      expect(find.text('Arrived'), findsOneWidget);
      expect(find.text('Guest arrived'), findsOneWidget);
      await tester.ensureVisible(find.text('Guest arrived'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guest arrived'));
      await tester.pumpAndSettle();
      expect(repo.arrived, isEmpty); // asks first: the points cannot be taken back
      await tester.tap(find.text('Yes, arrived'));
      await tester.pumpAndSettle();
      expect(repo.arrived, ['today']);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('Rewards lists the image’s four ways and opens the invite sheet', (tester) async {
      await show(tester, const Scaffold(body: RewardsScreen()));
      for (final t in ['Dine at', 'Book activities', 'Invite friends', 'Complete']) {
        expect(find.textContaining(t), findsOneWidget);
      }
      expect(find.text('+20 points'), findsNWidgets(4));
      await tester.tap(find.textContaining('Invite friends'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Points earned: 40'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'WRONG1');
      await tester.pump();
      await tester.tap(find.text('Save code'));
      await tester.pumpAndSettle();
      expect(find.text('Nobody has this code'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ABC234');
      await tester.pump();
      await tester.tap(find.text('Save code'));
      await tester.pumpAndSettle();
      expect(repo.invites, ['ABC234']);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('A long-standing member is not asked for an invite code', (tester) async {
      repo.newMember = false;
      await show(tester, const Scaffold(body: RewardsScreen()));
      await tester.tap(find.textContaining('Invite friends'));
      await tester.pumpAndSettle();
      expect(find.text('Share my code'), findsNothing); // no code on the stand-in profile
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Custom cards skip inactive places and follow edited order', (tester) async {
      const a = {'place_id': '1', 'title': 'First'};
      const b = {'place_id': '1', 'title': 'Second'};
      final row = HomeRow('custom-A', 'Weekend', 2, [
        b,
        {'place_id': 'gone', 'title': 'Removed'},
        a,
        {...a, 'visible': false}
      ]);
      await show(tester, Scaffold(body: HomeCards(row: row)));
      expect(find.text('Removed'), findsNothing);
      expect(find.text('First'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Second')).dx, lessThan(tester.getTopLeft(find.text('First')).dx));
    });

    testWidgets('Pinned restaurants retain the normal venue and ranked cards', (tester) async {
      for (final id in ['nearby', 'top']) {
        final row = HomeRow(id, 'My choices', 0, [
          {'place_id': '1'},
          {'place_id': 'gone'},
          {'place_id': '1', 'visible': false}
        ]);
        await show(tester, Scaffold(body: HomeCards(row: row)));
        expect(find.text('My choices'), findsOneWidget);
        expect(find.text('The Grill'), findsOneWidget);
        expect(find.text('4.9'), findsOneWidget);
        expect(find.text('View all →'), findsOneWidget);
      }
    });

    testWidgets('Manual plan title and stops survive a refresh', (tester) async {
      final row = HomeRow('plans', 'My evening', 0, [
        {'place_id': '1', 'title': 'Dinner by the river', 'second': 'gone'}
      ]);
      await show(tester, Scaffold(body: HomeCards(row: row)));
      expect(find.text('Dinner by the river'), findsOneWidget);
      expect(find.textContaining('The Grill'), findsOneWidget);
      expect(find.text('View venue →'), findsOneWidget);
    });

    testWidgets('Full itinerary survives inactive and duplicate stops, in both card layouts', (tester) async {
      app.extra = [
        for (final id in ['2', '3', '4'])
          Place.fromJson(
              {'id': id, 'name': 'Stop $id', 'area': 'Baghdad', 'category': 'cafe', 'type_label': 'Coffee'})
      ];
      for (final columns in [0, 2]) {
        final row = HomeRow('plans', 'My evening', columns, [
          {
            'place_id': '1',
            'second': '3',
            'title': 'Route',
            'stops': [
              {'place_id': '1', 'time': '18:00'},
              {'place_id': '3', 'note': 'Garden'},
              {'place_id': 'gone', 'note': 'Hidden'},
              {'place_id': '2', 'time': '99:42'},
              {'place_id': '3', 'note': 'Duplicate'},
              {'place_id': '4', 'time': '22:15', 'note': 'On the terrace'},
            ]
          }
        ]);
        await show(tester, Scaffold(body: HomeCards(row: row)));
        expect(find.textContaining('4 stops'), findsOneWidget);
        await tester.tap(find.textContaining('View plan'));
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
        for (final s in [
          '18:00',
          'Garden',
          '22:15',
          'On the terrace',
          'The Grill',
          'Stop 3',
          'Stop 2',
          'Stop 4'
        ]) {
          expect(inSheet(s), findsOneWidget);
        }
        for (final s in ['99:42', 'Duplicate', 'Hidden']) {
          expect(inSheet(s), findsNothing);
        }
        expect(tester.getTopLeft(inSheet('Stop 3')).dy, lessThan(tester.getTopLeft(inSheet('Stop 2')).dy));
        expect(tester.getTopLeft(inSheet('Stop 2')).dy, lessThan(tester.getTopLeft(inSheet('Stop 4')).dy));
        Navigator.of(tester.element(sheet)).pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Small screen can scroll a long plan to its final stop', (tester) async {
      language.value = AppLanguage.ar;
      app.extra = [
        for (int n = 2; n <= 12; n++)
          Place.fromJson(
              {'id': '$n', 'name': 'محطة $n', 'area': 'بغداد', 'category': 'cafe', 'type_label': 'قهوة'})
      ];
      final row = HomeRow('plans', 'خطة الليلة', 0, [
        {
          'place_id': '1',
          'second': '2',
          'title': 'طلعة',
          'stops': [
            for (int n = 1; n <= 12; n++) {'place_id': '$n', 'note': 'استراحة $n'}
          ]
        }
      ]);
      await show(tester, Scaffold(body: HomeCards(row: row)));
      tester.view.physicalSize = const Size(320, 600);
      await tester.pumpAndSettle();
      await tester.tap(find.text('طلعة'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('محطة 12'));
      await tester.pumpAndSettle();
      expect(find.text('محطة 12').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Account separates admin, owner, dual and staff entries', (tester) async {
      await show(tester, const AccountScreen());
      final admin = find.text('Outly administration');
      final owner = find.text('My business');
      expect(admin, findsNothing);
      expect(owner, findsNothing);
      app.change(isAdmin: true);
      await tester.pumpAndSettle();
      expect(admin, findsOneWidget);
      expect(owner, findsNothing);
      app.change(isAdmin: true, venueRole: 'owner');
      await tester.pumpAndSettle();
      expect(admin, findsOneWidget);
      expect(owner, findsOneWidget);
      app.change(venueRole: 'staff');
      await tester.pumpAndSettle();
      expect(find.text('Staff desk'), findsOneWidget);
      expect(admin, findsNothing);
      expect(owner, findsNothing);
    });

    testWidgets('Direct admin route requests data only with admin access', (tester) async {
      app.change(venueRole: 'owner');
      await show(tester, const WorkspaceGate(admin: true, child: AppDashboard()));
      expect(repo.summaries, 0);
      app.change(isAdmin: true);
      await tester.pumpAndSettle();
      expect(repo.summaries, 1);
      expect(find.text('Owners and staff'), findsOneWidget);
      expect(find.text('Scan code'), findsNothing);
      app.change();
      await tester.pumpAndSettle();
      expect(find.text('Owners and staff'), findsNothing);
      expect(find.text('Refresh access'), findsOneWidget);
    });

    testWidgets('Venue routes require assignments and drop privileges on role change', (tester) async {
      app.change(isAdmin: true);
      await show(tester, const WorkspaceGate(child: OwnerScreen()));
      expect(find.textContaining(RegExp('Scan (offer )?code')), findsNothing);
      app.change(venueRole: 'staff');
      await tester.pumpAndSettle();
      expect(find.text('Scan offer code'), findsOneWidget);
      expect(find.text('Insights'), findsNothing);
      expect(repo.insights, 0);
      app.change(venueRole: 'owner');
      await tester.pumpAndSettle();
      expect(find.text('Insights'), findsOneWidget);
      expect(repo.insights, 1);
      expect(find.text('Owners and staff'), findsNothing);
      app.change();
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp('Scan (offer )?code')), findsNothing);
      expect(find.text('Insights'), findsNothing);
      expect(find.text('Refresh access'), findsOneWidget);
    });
  });

  group('Edit mode', () {
    late _WorkspaceState app;
    setUp(() {
      language.value = AppLanguage.en;
      app = _WorkspaceState()
        ..admin = true
        ..homeSettings = {
          'sections': [
            {'id': 'ask', 'visible': true},
            {'id': 'events', 'visible': true, 'title': 'الفعاليات عندنا', 'title_en': 'What’s on'},
            {'id': 'areas', 'visible': false},
          ]
        };
    });
    tearDown(() {
      language.value = AppLanguage.ar;
      copyOverrides = const {};
    });

    Future<void> show(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(390, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(providers: [
        Provider<Repository>.value(value: _WorkspaceRepo()),
        ChangeNotifierProvider<AppState>.value(value: app),
      ], child: MaterialApp(theme: buildTheme(), builder: (_, child) => TourStrip(child: child!), home: home)));
      await tester.pumpAndSettle();
    }

    List<String> order() => [for (final r in app.homeSettings['sections'] as List) r['id'] as String];

    testWidgets('A choice takes over from the cards fixed in the nearby row', (tester) async {
      app.editing = false;
      app.homeSettings = {
        'sections': [
          {
            'id': 'nearby',
            'title': 'Sports',
            'cards': [
              {'place_id': '1'}
            ]
          },
          for (final id in HomeLayout.defaults)
            if (id != 'nearby') {'id': id, 'visible': false}
        ]
      };
      await show(tester, const ExploreScreen());
      expect(find.text('Sports'), findsOneWidget);
      expect(find.text('In Baghdad'), findsNothing);
      await tester.tap(find.text('Coffee'));
      await tester.pumpAndSettle();
      expect(find.text('Sports'), findsNothing);
      expect(find.text('In Baghdad'), findsOneWidget);
      await tester.tap(find.text('Tonight'));
      await tester.pumpAndSettle();
      expect(find.text('Sports'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Guests see no edit control on any page', (tester) async {
      for (final page in [
        const ExploreScreen(),
        const PlaceScreen(placeId: '1'),
        const Scaffold(body: RewardsScreen()),
        const AskScreen()
      ]) {
        await show(tester, page);
        expect(find.byType(EditPill), findsNothing);
        expect(find.byType(EditPlaceButton), findsNothing);
        expect(find.text('Edit mode'), findsNothing);
      }
    });

    testWidgets('Rows move, hide and come back in place', (tester) async {
      app.edit(true);
      await show(tester, const ExploreScreen());
      expect(find.text('Areas · hidden'), findsOneWidget);
      await tester.tap(find.byTooltip('Move down: Ask Outly'));
      await tester.pumpAndSettle();
      expect(order().take(3), ['events', 'ask', 'areas']);
      await tester.tap(find.byTooltip('Show: Areas'));
      await tester.pumpAndSettle();
      expect((app.homeSettings['sections'] as List)[2]['visible'], true);
      await tester.tap(find.byTooltip('Hide: What’s on'));
      await tester.pumpAndSettle();
      expect(find.text('What’s on · hidden'), findsOneWidget);
      // «As a guest» drops every control and the hidden row.
      await tester.tap(find.text('As a guest'));
      await tester.pumpAndSettle();
      expect(find.byType(EditPill), findsNothing);
      expect(find.textContaining('What’s on'), findsNothing);
    });

    testWidgets('A row’s titles and a new card are saved for both languages', (tester) async {
      app.edit(true);
      await show(tester, const ExploreScreen());
      await tester.tap(find.byTooltip('Edit: What’s on'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'This week');
      await tester.tap(find.text('Add a card'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(ListTile), matching: find.text('The Grill')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(2), 'ليلة العود'); // after the row’s own two fields
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final row = (app.homeSettings['sections'] as List)[1] as Map;
      expect(row['title'], 'الفعاليات عندنا');
      expect(row['title_en'], 'This week');
      expect(row['cards'], [
        {'place_id': '1', 'title': 'ليلة العود'}
      ]);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('Page texts change in one language and return when emptied', (tester) async {
      app.edit(true);
      await show(tester, const Scaffold(body: RewardsScreen()));
      Future<void> title(String text) async {
        await tester.tap(find.text('Edit this page’s texts'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(1), text);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 6));
      }

      await title('Your Outly club');
      expect(copy('rewards.title'), 'Your Outly club');
      expect(app.homeSettings['texts'], {
        'rewards.title': {'ar': null, 'en': 'Your Outly club'}
      });
      language.value = AppLanguage.ar;
      expect(copy('rewards.title'), 'المكافآت والعضوية');
      language.value = AppLanguage.en;
      await title('');
      expect(copy('rewards.title'), 'Rewards & Membership');
      expect(app.homeSettings['texts'], isEmpty);
    });

    testWidgets('The place page offers every tool', (tester) async {
      app.edit(true);
      await show(tester, const PlaceScreen(placeId: '1'));
      for (final t in ['Info and photos', 'Bookings, offers, menu', 'Feature it', 'Hide from the app']) {
        expect(find.text(t), findsOneWidget);
      }
    });
  });

  testWidgets('Only an unexpired code for the selected venue can confirm a visit', (tester) async {
    final repo = _Codes();
    final app = _State();
    language.value = AppLanguage.en;
    addTearDown(() => language.value = AppLanguage.ar);
    Future<void> scan(String code, String venue) async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<Repository>.value(value: repo),
          ChangeNotifierProvider<AppState>.value(value: app),
        ],
        child: MaterialApp(
            theme: buildTheme(),
            home: RedeemScreen(key: ValueKey('$code-$venue'), code: code, placeId: venue)),
      ));
      await tester.pumpAndSettle();
    }

    final button = find.text('Confirm visit and redeem');
    await scan('ABC123', '2');
    expect(button, findsNothing);
    expect(find.text('Guest'), findsNothing);
    await scan('EXPIRE', '1');
    expect(button, findsNothing);
    await scan('ABC123', '1');
    expect(find.text('Guest'), findsOneWidget);
    expect(repo.confirmed, 0);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(repo.confirmed, 1);
    expect(find.text('Visit confirmed'), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('A venue can change its cover and remove photos before saving', (tester) async {
    language.value = AppLanguage.en;
    addTearDown(() => language.value = AppLanguage.ar);
    var photos = [
      VenuePhoto.added(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=')),
      VenuePhoto.added(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='))
    ];
    final second = photos.last;
    await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
            body: StatefulBuilder(
                builder: (_, update) => VenuePhotos(
                    photos: photos, busy: false, onChanged: (items) => update(() => photos = items))))));
    await tester.tap(find.text('Set as cover'));
    await tester.pump();
    expect(photos.first, same(second));
    await tester.tap(find.byTooltip('Remove photo').first);
    await tester.pump();
    expect(photos.length, 1);
    expect(photos.first, isNot(same(second)));
    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pump();
    expect(photos, isEmpty);
  });

  testWidgets('Assistant keeps input and send state through rotation and keyboard', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(providers: [
      Provider<Repository>.value(value: _Repo()),
      ChangeNotifierProvider<AppState>.value(value: _State()),
    ], child: MaterialApp(theme: buildTheme(), home: const ReadingPane(AskScreen(), limit: 680))));
    await tester.pumpAndSettle();
    final send = find.ancestor(of: find.byIcon(Icons.send_outlined), matching: find.byType(Tappable));
    expect(tester.widget<Tappable>(send).onTap, isNull);
    expect(tester.getSize(find.byType(AskScreen)).width, 680);
    await tester.enterText(find.byType(TextField), 'مطاعم');
    tester.view.physicalSize = const Size(667, 320);
    tester.view.viewInsets = FakeViewPadding(bottom: 195);
    await tester.pumpAndSettle();
    expect(tester.widget<Tappable>(send).onTap, isNotNull);
    expect(find.text('مطاعم'), findsOneWidget);
    expect(send.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('High contrast removes blur and reduced motion skips press scaling', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(MaterialApp(
          home: MediaQuery(
        data: MediaQueryData(highContrast: reduced, disableAnimations: reduced),
        child: GlassSurface(child: Tappable(onTap: () {}, child: const Text('Outly'))),
      )));
      final blur = find.descendant(of: find.byType(GlassSurface), matching: find.byType(BackdropFilter));
      expect(blur, reduced ? findsNothing : findsOneWidget);
      final press = await tester.startGesture(tester.getCenter(find.text('Outly')));
      await tester.pump(const Duration(milliseconds: 160));
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, reduced ? 1 : .94);
      await press.up();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
    }
  });

  testWidgets('Compact phone with floating tabs, map and menu', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = FakeViewPadding(top: 24, bottom: 10);
    addTearDown(tester.view.reset);
    final app = _State();
    final router = GoRouter(routes: [
      StatefulShellRoute(
          navigatorContainerBuilder: AppTabs.buildContainer,
          builder: (context, state, shell) => NavShell(shell: shell),
          branches: [
            for (final (path, page) in <(String, Widget)>[
              ('/', const ExploreScreen()),
              ('/map', const MapScreen()),
              ('/ask', const AskScreen()),
              ('/rewards', const RewardsScreen()),
              ('/account', const AccountScreen())
            ])
              StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, __) => page)])
          ])
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<Repository>.value(value: _Repo()),
          ChangeNotifierProvider<AppState>.value(value: app)
        ],
        child: MaterialApp.router(
            theme: buildTheme(),
            routerConfig: router,
            builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!))));
    await tester.pumpAndSettle();
    expect(find.text('وين نطلع الليلة؟'), findsOneWidget);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.pumpAndSettle();
    await tester.tap(find.text('الخريطة'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(tester.getSize(find.byType(FlutterMap)).height, greaterThan(180));
    final filters = find.byKey(const ValueKey('mapFilters'));
    expect(find.text('اكتشف الخريطة'), findsNothing);
    expect(find.descendant(of: filters, matching: find.text('مطاعم')), findsOneWidget);
    expect(find.descendant(of: filters, matching: find.text('المنطقة')), findsOneWidget);
    // A pan at the same zoom should move the pins without regrouping them.
    final layer = find.byType(MarkerLayer).first;
    final pins = tester.widget<MarkerLayer>(layer);
    final controller = MapController.of(tester.element(layer));
    final camera = controller.camera;
    expect(controller.move(camera.center, camera.zoom, offset: const Offset(12, 0)), isTrue);
    await tester.pumpAndSettle();
    expect(tester.widget<MarkerLayer>(layer), same(pins));
    controller.move(camera.center, camera.zoom);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('اسأل')).dx, closeTo(160, 2));
    await tester.tap(find.text('اسأل'));
    await tester.pumpAndSettle();
    expect(find.byType(AskScreen), findsOneWidget);
    await tester.tap(find.text('الخريطة'));
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('venueHandle'));
    final initial = tester.getCenter(handle);
    final drag = await tester.startGesture(initial);
    await drag.moveBy(const Offset(0, 24));
    await drag.moveBy(const Offset(0, 62));
    await tester.pump();
    expect(tester.getCenter(handle).dy, greaterThan(initial.dy + 30));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('ابحث بهالمنطقة'), findsOneWidget);
    expect(find.text('اكتشف').hitTestable(), findsOneWidget);
    await tester.drag(handle, const Offset(0, -116));
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle).dy, closeTo(initial.dy, 1));
    for (final size in const [Size(844, 390), Size(1024, 768)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('discoveryPanel'))).dx, greaterThan(size.width / 2));
      expect(tester.getCenter(handle).dy, lessThan(size.height / 3));
      expect(tester.takeException(), isNull);
    }
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle).dy, closeTo(initial.dy, 1));
    await tester.tap(find.text('المكافآت'));
    await tester.pumpAndSettle();
    expect(find.text('المكافآت والعضوية').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(find.byType(MemberCard).hitTestable(), findsOneWidget);
    final ctx = tester.element(find.byType(MemberCard));
    showMenuSheet(ctx, app.places.first, const [
      MenuItem(
          id: '1', placeId: '1', section: 'أطباق رئيسية', name: 'مشويات مشكلة', price: 35000, popular: true)
    ]);
    await tester.pumpAndSettle();
    expect(find.text('مشويات مشكلة'), findsOneWidget);
    expect(find.text('الأكثر طلباً'), findsOneWidget);
  });

  testWidgets('Owner controls and dashboard sections on a small phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<Repository>.value(value: _Repo()),
          ChangeNotifierProvider<AppState>.value(value: _State())
        ],
        child: MaterialApp(
            theme: buildTheme(),
            home: const Directionality(textDirection: TextDirection.rtl, child: OwnerScreen()))));
    await tester.pumpAndSettle();
    expect(find.text('لوحة مالك المكان'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(find.text('240'), findsOneWidget);
    await tester.tap(find.text('الحجوزات').last);
    await tester.pumpAndSettle();
    expect(find.text('ماكو حجوزات جاية.'), findsOneWidget);
    await tester.tap(find.text('العروض').first);
    await tester.pumpAndSettle();
    expect(find.text('فعالية جديدة'), findsOneWidget);
    await tester.tap(find.text('المنيو').first);
    await tester.pumpAndSettle();
    expect(find.text('أكلة جديدة'), findsOneWidget);
  });

  for (final lang in AppLanguage.values) {
    testWidgets('Outly screens at phone width in $lang', (tester) async {
      language.value = lang;
      addTearDown(() => language.value = AppLanguage.ar);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final app = _State();
      Future<void> show(Widget page) async {
        await tester.pumpWidget(MultiProvider(
            providers: [
              Provider<Repository>.value(value: _Repo()),
              ChangeNotifierProvider<AppState>.value(value: app)
            ],
            child: MaterialApp(
                theme: buildTheme(),
                home: Directionality(
                    textDirection: isEn ? TextDirection.ltr : TextDirection.rtl, child: page))));
        await tester.pump();
        if (page is! ExploreScreen &&
            page is! ProfileScreen &&
            page is! SearchScreen &&
            page is! PlaceScreen &&
            page is! MapScreen) expect(find.text('Outly'), findsOneWidget);
      }

      await show(const MapScreen());
      expect(find.text('The Grill'), findsWidgets);
      final original = tester.getSize(find.byType(FlutterMap)).height;
      final handle = find.byKey(const ValueKey('venueHandle'));
      final pin = find.byKey(const ValueKey('pin-1'));
      final close = find.byTooltip(isEn ? 'Close preview' : 'غلق البطاقة');
      final restaurants = find.text(isEn ? 'Restaurants' : 'مطاعم');
      final open = find.text(isEn ? 'Open now' : 'مفتوح الآن');
      final discover = find.text(isEn ? 'Discover' : 'اكتشف');
      await tester.pumpAndSettle();
      expect(close, findsNothing);
      expect(discover, findsOneWidget);
      final mid = tester.getCenter(handle).dy;
      await tester.tap(pin);
      await tester.pumpAndSettle();
      expect(close, findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(discover, findsOneWidget);
      expect(tester.getCenter(handle).dy, closeTo(mid, 1));
      await Scrollable.of(tester.element(restaurants))
          .position
          .ensureVisible(tester.renderObject(restaurants));
      await tester.pumpAndSettle();
      await tester.tap(restaurants);
      await tester.pumpAndSettle();
      expect(open, findsOneWidget);
      expect(find.text(isEn ? 'Cuisines' : 'نوع المطبخ'), findsOneWidget);
      await tester.tap(pin);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(open, findsOneWidget);
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getCenter(handle).dy, lessThan(60));
      expect(tester.getSize(find.byType(FlutterMap)).height, equals(original));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getCenter(handle).dy, greaterThan(mid + 120));
      await Scrollable.of(tester.element(restaurants))
          .position
          .ensureVisible(tester.renderObject(restaurants));
      await tester.pumpAndSettle();
      await tester.tap(restaurants);
      await tester.pumpAndSettle();
      expect(discover, findsOneWidget);
      await tester.tap(find.byTooltip(isEn ? 'Search map' : 'بحث بالخريطة'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('The Grill'), findsNothing);
      expect(find.text(isEn ? 'No matching places' : 'ماكو أماكن مطابقة'), findsOneWidget);
      await show(const ExploreScreen());
      expect(find.text(isEn ? 'Where to tonight?' : 'وين نطلع الليلة؟'), findsOneWidget);
      final search = find.text(isEn ? 'Find a place or event' : 'دوّر على مكان أو فعالية');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 350));
      expect(search.hitTestable(), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -1600));
      await tester.pumpAndSettle();
      expect(find.text(isEn ? 'Back to top' : 'ارجع لفوك'), findsOneWidget);
      await tester.tap(find.text(isEn ? 'Back to top' : 'ارجع لفوك'));
      await tester.pumpAndSettle();
      // One venue is not a plan: no invented times, and the button opens the venue itself.
      expect(find.text(isEn ? 'View venue →' : 'شوف المكان ←'), findsOneWidget);
      expect(find.textContaining('19:00'), findsNothing);
      await show(const SearchScreen(initialQuery: 'ليلة عود'));
      expect(find.text('ليلة عود'), findsWidgets);
      expect(find.byType(EventCard), findsOneWidget);
      await show(const AccountScreen());
      expect(find.byType(MemberCard), findsOneWidget);
      expect(find.text('Dana'), findsOneWidget);
      await show(const ProfileScreen());
      expect(find.byType(MemberCard), findsOneWidget);
      await show(const AskScreen());
      await show(const RewardsScreen());
      expect(find.byType(PointsSummary), findsOneWidget);
      expect(tester.getTopLeft(find.text('350')).dy,
          lessThan(tester.getTopLeft(find.textContaining(isEn ? 'Progress to' : 'التقدم لمستوى')).dy));
      showMenuSheet(tester.element(find.byType(PointsSummary)), app.places.first, const [
        MenuItem(id: 'm1', placeId: '1', name: 'Espresso', section: 'Drinks', price: 3000),
        MenuItem(id: 'm2', placeId: '1', name: 'Brownie', section: 'Desserts', popular: true, price: 4500)
      ]);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'brown');
      await tester.pump();
      expect(find.text('Espresso'), findsNothing);
      expect(find.text('Brownie'), findsOneWidget);
      await tester.tap(find.text('Drinks').first);
      await tester.pump();
      expect(find.text('Brownie'), findsNothing);
      Navigator.pop(tester.element(find.byType(TextField)));
      await tester.pumpAndSettle();
      await show(const PlaceScreen(placeId: '1'));
      await tester.tap(find.text(isEn ? 'Reviews' : 'التقييمات').first);
      await tester.pump();
      expect(find.text(isEn ? 'Reviews & Ratings' : 'التقييمات والآراء'), findsOneWidget);
    });
  }
}
