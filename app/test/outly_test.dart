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
  bool get signedIn => true;
  @override
  bool get placesLoading => false;
  @override
  Profile get profile => Profile(id: '1', displayName: 'Dana', points: 350, notifications: true, createdAt: DateTime(2025));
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
  List<Offer> get offers => [];
  @override
  List<Offer> offersFor(String placeId) => [];
  @override
  List<CityEvent> eventsFor(String placeId) => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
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
            providers: [Provider<Repository>.value(value: _Repo()), ChangeNotifierProvider<AppState>.value(value: app)],
            child: MaterialApp(
                theme: buildTheme(),
                home: Directionality(textDirection: isEn ? TextDirection.ltr : TextDirection.rtl, child: page))));
        await tester.pump();
        expect(find.text('Outly'), findsOneWidget);
      }

      await show(const MapScreen());
      expect(find.text("The Grill"), findsOneWidget);
      await tester.enterText(find.byType(TextField), "xyz");
      await tester.pump();
      expect(find.text("The Grill"), findsNothing);
      await show(const AskScreen());
      await show(const WalletScreen());
      await show(const PlaceScreen(placeId: '1'));
      await tester.tap(find.text(isEn ? 'Reviews' : 'التقييمات').first);
      await tester.pump();
      expect(find.text(isEn ? 'Reviews & Ratings' : 'التقييمات والآراء'), findsOneWidget);
    });
  }
}
