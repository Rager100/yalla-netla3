import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/screens/admin/provision.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class _Session extends ChangeNotifier implements AppState {
  @override
  bool get touring => false;
  @override
  bool get editing => false;
  bool admin = false;
  @override
  Future<void> refreshPlaces() async {}
  @override
  Place? placeById(String id) => null;
  @override
  Profile get profile => Profile(
      id: 'account',
      displayName: 'Admin',
      points: 0,
      notifications: true,
      createdAt: DateTime(2026),
      isAdmin: admin);
  @override
  List<Place> get places => const [
        Place(
            id: '1',
            name: 'Dijla',
            area: 'Baghdad',
            category: PlaceCategory.cafe,
            typeLabel: 'Cafe',
            priceLevel: 2,
            rating: 0,
            reviewCount: 0,
            color: Colors.blue)
      ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Api extends Fake implements Repository {
  String? linked;
  String? published;
  @override
  Future<String> adminCreateOwner(
      {required String email, required String name, required String placeId}) async {
    linked = '$name/$email/$placeId';
    return 'created';
  }

  @override
  Future<String> adminAddPlace(
      {required String name,
      required String area,
      required String phone,
      required PlaceCategory category,
      required double lat,
      required double lng,
      required int price}) async {
    published = '$name/$area/${category.name}/$price';
    return 'new';
  }
}

void main() {
  late _Api api;
  late _Session session;
  Future<void> setup(WidgetTester t, {bool admin = true}) async {
    language.value = AppLanguage.en;
    session = _Session()..admin = admin;
    api = _Api();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: session),
          Provider<Repository>.value(value: api)
        ],
        child: MaterialApp(
            theme: buildTheme(), home: Scaffold(body: DirectoryActions(selected: '1', onAdded: (_) {})))));
  }

  testWidgets('No provisioning controls for non-admins', (t) async {
    await setup(t, admin: false);
    expect(find.text('Add venue'), findsNothing);
    expect(find.text('Create owner account'), findsNothing);
  });
  testWidgets('Owner creation requires confirmation with the correct email and venue', (t) async {
    await setup(t);
    await t.tap(find.text('Create owner account'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Dana');
    await t.enterText(find.byType(TextFormField).last, 'Dana@Example.org');
    await t.ensureVisible(find.text('Review access'));
    await t.tap(find.text('Review access'));
    await t.pumpAndSettle();
    expect(api.linked, isNull);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(api.linked, isNull);
    await t.tap(find.text('Review access'));
    await t.pumpAndSettle();
    await t.tap(find.text('Create and send'));
    await t.pumpAndSettle();
    expect(api.linked, 'Dana/dana@example.org/1');
    expect(find.text('Account linked'), findsOneWidget);
  });
  testWidgets('A new venue needs an explicit map pin', (t) async {
    await setup(t);
    await t.tap(find.text('Add venue'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).at(0), 'Dijla');
    await t.enterText(find.byType(TextFormField).at(1), 'Karrada');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Publish venue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Publish venue'));
    await t.pumpAndSettle();
    expect(api.published, isNull);
    expect(find.text('Tap the map to set a pin'), findsOneWidget);
    await t.tap(find.byType(FlutterMap));
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Publish venue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Publish venue'));
    await t.pumpAndSettle();
    expect(api.published, 'Dijla/Karrada/restaurant/0');
  });
}
