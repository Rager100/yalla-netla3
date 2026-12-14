import 'package:go_router/go_router.dart';
import 'package:yalla_netla3/main.dart' show NavShell;
import 'package:yalla_netla3/screens/user/account_screen.dart';
import 'package:yalla_netla3/screens/user/explore_screen.dart';
import 'package:yalla_netla3/widgets/member_card.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/screens/user/account_pages.dart';
import 'package:yalla_netla3/screens/user/ask_screen.dart';
import 'package:yalla_netla3/screens/user/map_screen.dart';
import 'package:yalla_netla3/screens/user/place_screen.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';

class _Repo extends Fake implements Repository {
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
  void recordVisit(String id) {}
  @override
  List<Place> get recentPlaces => places;
  @override
  Future<void> loadPlaces() async {}
  @override
  String? get placesError => null;
  @override
  List<Membership> get memberships => [];
  @override
  List<CityEvent> get events => [];
  @override
  bool get signedIn => true;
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
  Place placeById(String id) => places.first;
  @override
  List<Offer> get offers => const [Offer(id: 'id', placeId: '1', title: 'Coffee & cake')];
  @override
  List<Offer> offersFor(String placeId) => [];
  @override
  List<CityEvent> eventsFor(String placeId) => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Compact phone with floating tabs, map and menu', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = FakeViewPadding(top: 24, bottom: 10);
    addTearDown(tester.view.reset);
    final app = _State();
    final router = GoRouter(routes: [
      StatefulShellRoute.indexedStack(builder: (context, state, shell) => NavShell(shell: shell), branches: [
        for (final (path, page) in <(String, Widget)>[
          ('/', const ExploreScreen()),
          ('/map', const MapScreen()),
          ('/trips', const SizedBox()),
          ('/review', const SizedBox()),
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
    expect(find.text('وين نطلع؟'), findsOneWidget);
    await tester.tap(find.text('الخريطة'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(tester.getSize(find.byType(FlutterMap)).height, greaterThan(180));
    await tester.drag(find.text('The Grill').last, const Offset(0, 130));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(find.byType(MemberCard), findsOneWidget);
    final ctx = tester.element(find.byType(MemberCard));
    showMenuSheet(ctx, app.places.first, const [
      MenuItem(id: '1', placeId: '1', section: 'أطباق رئيسية', name: 'مشويات مشكلة', price: 35000, popular: true)
    ]);
    await tester.pumpAndSettle();
    expect(find.text('مشويات مشكلة'), findsOneWidget);
    expect(find.text('الأكثر طلباً'), findsOneWidget);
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
                home: Directionality(textDirection: isEn ? TextDirection.ltr : TextDirection.rtl, child: page))));
        await tester.pump();
        if (page is! ExploreScreen && page is! ProfileScreen) expect(find.text('Outly'), findsOneWidget);
      }

      await show(const MapScreen());
      expect(find.text('The Grill'), findsWidgets);
      final original = tester.getSize(find.byType(FlutterMap)).height;
      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pump();
      expect(tester.getSize(find.byType(FlutterMap)).height, greaterThan(original + 100));
      await tester.tap(find.byIcon(Icons.fullscreen_exit));
      await tester.pump();
      await tester.tap(find.text(isEn ? 'Cinema' : 'سينما'));
      await tester.pump();
      expect(find.text('The Grill'), findsNothing);
      await tester.tap(find.text(isEn ? 'All' : 'الكل'));
      await tester.pump();
      expect(find.text('The Grill'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pump();
      expect(find.text('The Grill'), findsNothing);
      await show(const ExploreScreen());
      expect(find.text(isEn ? 'Recently viewed' : 'شفتها مؤخراً'), findsOneWidget);
      final search = find.text(isEn ? 'Places to go, things to do, cafés…' : 'مطاعم، كافيهات، أماكن ترفيه…');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 350));
      expect(search.hitTestable(), findsOneWidget);
      await show(const AccountScreen());
      expect(find.byType(MemberCard), findsOneWidget);
      expect(find.text('Dana'), findsOneWidget);
      await show(const ProfileScreen());
      expect(find.byType(MemberCard), findsOneWidget);
      await show(const AskScreen());
      await show(const WalletScreen());
      expect(find.byType(MemberCard), findsOneWidget);
      expect(tester.getTopLeft(find.text('350')).dy,
          lessThan(tester.getTopLeft(find.textContaining(isEn ? 'Level ·' : 'المستوى ·')).dy));
      showMenuSheet(tester.element(find.byType(MemberCard)), app.places.first, const [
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
