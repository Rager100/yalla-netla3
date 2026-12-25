import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/main.dart' as app;
import 'package:yalla_netla3/theme/yalla_theme.dart';

/// A signed-in walk through حسابي and the pages behind it, with a screenshot of
/// each, light and dark. Run on an iOS simulator with a test account:
///
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/account_tour_test.dart -d SIMULATOR_ID \
///     --dart-define=TOUR_EMAIL=... --dart-define=TOUR_PASSWORD=...
///
/// Screenshots land in build/tour/; progress goes to tour.log in the app's tmp folder.
const _email = String.fromEnvironment('TOUR_EMAIL');
const _password = String.fromEnvironment('TOUR_PASSWORD');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Draw frames continuously, like the real app, so each shot shows the page just opened.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final log = File('${Directory.systemTemp.path}/tour.log');

  void note(String s) => log.writeAsStringSync('${DateTime.now().toIso8601String()} $s\n', mode: FileMode.append);

  /// Lets real time pass (network, images): in a live test the app draws its own frames.
  Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
    await tester.pump();
    await Future<void>.delayed(Duration(seconds: seconds));
    await tester.pump();
  }

  testWidgets('account tour', (tester) async {
    if (_email.isEmpty || _password.isEmpty) {
      markTestSkipped('Pass TOUR_EMAIL and TOUR_PASSWORD with --dart-define.');
      return;
    }
    log.writeAsStringSync('');
    note('start');
    await app.main();
    await wait(tester, 4);
    await Supabase.instance.client.auth.signInWithPassword(email: _email, password: _password);
    await wait(tester, 5);
    note('signed in');

    Future<void> visit(String path, String name, {int seconds = 3}) async {
      GoRouter.of(tester.element(find.byType(app.NavShell))).go(path);
      await wait(tester, seconds);
      note('at $path');
      await binding.takeScreenshot(name);
      note('shot $name');
    }

    await visit('/', '01-home', seconds: 5);
    await visit('/map', '01-map', seconds: 5);
    await visit('/account/saved', '01-trips');
    await visit('/review', '01-review');
    await visit('/account', '02-account', seconds: 4);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -260));
    await wait(tester, 2);
    await binding.takeScreenshot('02-account-scrolled');
    await visit('/rewards', '03-wallet');
    await visit('/account/bookings', '04-bookings');
    await visit('/account/reviews', '05-reviews');
    await visit('/account/friends', '06-friends');
    await visit('/account/levels', '07-levels');
    await visit('/account/profile', '08-profile');
    await visit('/account/settings', '09-settings');
    await visit('/account/admin', '13-admin', seconds: 4);
    appearance.value = Appearance.dark;
    await wait(tester, 1);
    await visit('/account', '10-account-dark');
    await visit('/account/settings', '11-settings-dark');
    await visit('/account/bookings', '12-bookings-dark');
    // /owner sits outside the tab shell, so it goes last: dark, then light in place.
    await visit('/owner', '15-owner-dark', seconds: 5);
    appearance.value = Appearance.system;
    await wait(tester, 2);
    await binding.takeScreenshot('14-owner');
    note('done');
  });
}
