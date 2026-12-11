import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/main.dart' as app;
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// A signed-in walk through حسابي and the pages behind it, with a screenshot of
/// each, light and dark. Run on an iOS simulator with a test account:
///
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/account_tour_test.dart -d <simulator id> \
///     --dart-define=TOUR_EMAIL=... --dart-define=TOUR_PASSWORD=...
///
/// Screenshots land in build/tour/.
const _email = String.fromEnvironment('TOUR_EMAIL');
const _password = String.fromEnvironment('TOUR_PASSWORD');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Lets real time pass (network, images): in a live test the app draws its own frames.
  Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
    await tester.pump();
    await Future<void>.delayed(Duration(seconds: seconds));
    await tester.pump();
  }

  Future<void> shot(String name) async {
    debugPrint('tour: $name ${DateTime.now().toIso8601String()}');
    await binding.takeScreenshot(name);
  }

  Future<void> open(WidgetTester tester, String text) async {
    final f = find.text(text).first;
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await wait(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(CupertinoNavigationBarBackButton).last);
    await wait(tester, 2);
  }

  testWidgets('account tour', timeout: const Timeout(Duration(minutes: 6)), (tester) async {
    if (_email.isEmpty || _password.isEmpty) {
      markTestSkipped('Pass TOUR_EMAIL and TOUR_PASSWORD with --dart-define.');
      return;
    }
    await app.main();
    await wait(tester, 4);
    await Supabase.instance.client.auth.signInWithPassword(email: _email, password: _password);
    await wait(tester, 5);
    await shot('01-home');

    await tester.tap(find.byIcon(CupertinoIcons.person_crop_circle));
    await wait(tester, 4);
    await shot('02-account');

    for (final (row, name) in [
      ('محفظة النقاط', '03-wallet'),
      ('حجوزاتي', '04-bookings'),
      ('تقييماتي', '05-reviews'),
      ('ربعي', '06-friends'),
      ('المستويات والمزايا', '07-levels'),
    ]) {
      await open(tester, row);
      await shot(name);
      await back(tester);
    }

    await tester.tap(find.byType(Avatar).first); // the profile header
    await wait(tester);
    await shot('08-profile');
    await back(tester);

    await open(tester, 'الإعدادات');
    await shot('09-settings');
    appearance.value = Appearance.dark;
    await wait(tester, 2);
    await shot('10-settings-dark');
    await back(tester);
    await shot('11-account-dark');
    await open(tester, 'محفظة النقاط');
    await shot('12-wallet-dark');
    await back(tester);
    appearance.value = Appearance.system;
    await wait(tester, 1);
  });
}
