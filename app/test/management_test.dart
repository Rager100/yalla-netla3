import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:yalla_netla3/screens/auth/recovery.dart';
import 'package:yalla_netla3/screens/owner/management.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class Demo extends Fake implements Repository {
  String? email;
  @override
  Future<void> requestRecovery(String address) async {
    email = address;
  }
}

void main() {
  test('Only project-specific recovery links are accepted', () {
    const url = '${AppConfig.supabaseUrl}/auth/v1/verify?type=recovery&token=example';
    expect(recoveryHash(url), 'example');
    expect(recoveryHash(url.replaceFirst('recovery', 'signup')), isNull);
    expect(recoveryHash(url.replaceFirst('https:', 'http:')), isNull);
    expect(recoveryHash(url.replaceFirst(AppConfig.supabaseUrl, 'https://example.org')), isNull);
  });
  testWidgets('Reset request normalizes address and does not reveal account existence', (t) async {
    language.value = AppLanguage.en;
    final repo = Demo();
    await t.pumpWidget(Provider<Repository>.value(value: repo, child: const MaterialApp(home: RecoveryPage())));
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(repo.email, isNull);
    await t.enterText(find.byType(TextField), ' User@Example.org ');
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(repo.email, 'user@example.org');
    expect(find.textContaining('If your account exists'), findsOneWidget);
  });
  for (final lang in AppLanguage.values) {
    testWidgets('Management metrics and venue search $lang', (t) async {
      language.value = lang;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      String? selected;
      await t.pumpWidget(MaterialApp(
          home: Directionality(
              textDirection: isEn ? TextDirection.ltr : TextDirection.rtl,
              child: Scaffold(
                  body: SingleChildScrollView(
                      child: ManagementPanel(
                          data: Future.value({
                            'by_place': {'2': 3},
                            'urgent': 1,
                            'users': 75
                          }),
                          retry: () {},
                          venues: const [
                            Membership(placeId: '1', placeName: 'River', role: 'owner'),
                            Membership(placeId: '2', placeName: 'Garden', role: 'owner')
                          ],
                          selected: '1',
                          select: (id) => selected = id))))));
      await t.pumpAndSettle();
      expect(find.text('75'), findsOneWidget);
      await t.ensureVisible(find.text('River'));
      await t.pumpAndSettle();
      await t.tap(find.text('River'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'gard');
      await t.pumpAndSettle();
      await t.tap(find.text('Garden'));
      await t.pumpAndSettle();
      expect(selected, '2');
    });
  }
}
