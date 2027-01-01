import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/main.dart' as app;

/// Pre-launch walk: a customer under 250 points tries to book (locked sheet),
/// then the same account, as a place owner, opens the dashboard and the
/// in-app code scanner. Same run command as account_tour_test.dart.
const _email = String.fromEnvironment('TOUR_EMAIL');
const _password = String.fromEnvironment('TOUR_PASSWORD');
const _place = String.fromEnvironment('TOUR_PLACE', defaultValue: 'a8dd268f-dee5-4b49-a264-fbfe691499f7');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final log = File('${Directory.systemTemp.path}/tour.log');
  void note(String s) => log.writeAsStringSync('${DateTime.now().toIso8601String()} $s\n', mode: FileMode.append);

  Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
    await tester.pump();
    await Future<void>.delayed(Duration(seconds: seconds));
    await tester.pump();
  }

  testWidgets('launch tour', (tester) async {
    if (_email.isEmpty || _password.isEmpty) {
      markTestSkipped('Pass TOUR_EMAIL and TOUR_PASSWORD with --dart-define.');
      return;
    }
    log.writeAsStringSync('');
    await app.main();
    await wait(tester, 4);
    await Supabase.instance.client.auth.signInWithPassword(email: _email, password: _password);
    await wait(tester, 5);
    note('signed in');
    // Grab the router while the tab shell is on screen: /place sits outside it.
    final nav = GoRouter.of(tester.element(find.byType(app.NavShell)));
    GoRouter router() => nav;

    router().push('/place/$_place');
    await wait(tester, 5);
    await binding.takeScreenshot('20-place');
    final book = find.text('احجز طاولة · ببلاش');
    expect(book, findsOneWidget);
    await tester.tap(book);
    await wait(tester, 3);
    await binding.takeScreenshot('21-booking-locked');
    expect(find.text('الحجز لأعضاء «مستكشف»'), findsOneWidget);
    note('booking locked shown');
    await tester.tapAt(const Offset(200, 80)); // dismiss the sheet
    await wait(tester, 2);

    router().go('/owner');
    await wait(tester, 5);
    await binding.takeScreenshot('22-owner');
    final scan = find.text('امسح كود');
    expect(scan, findsWidgets);
    await tester.tap(scan.first);
    await wait(tester, 4);
    await binding.takeScreenshot('23-scanner');
    note('scanner shown');
  });
}
