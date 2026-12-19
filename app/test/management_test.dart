import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:yalla_netla3/screens/auth/recovery.dart';
import 'package:yalla_netla3/screens/admin/management.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class Demo extends Fake implements Repository {
  String? email;
  bool limited = false;
  @override
  Future<void> verifyRecovery(String email, String input) async {
    if (input.startsWith('http://localhost')) throw const FormatException();
    throw const AuthException('Expired', code: 'otp_expired', statusCode: '403');
  }

  @override
  Future<void> requestRecovery(String address) async {
    if (limited) throw const AuthException('Slow down', statusCode: '429');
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
    await t
        .pumpWidget(Provider<Repository>.value(value: repo, child: const MaterialApp(home: RecoveryPage())));
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(repo.email, isNull);
    await t.enterText(find.byType(TextField), ' User@Example.org ');
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(repo.email, 'user@example.org');
    expect(find.textContaining('If your account exists'), findsOneWidget);
    expect(find.text('Verify'), findsNothing);
    expect(t.widget<TextButton>(find.byType(TextButton)).onPressed, isNull);
    await t.tap(find.text('Enter a code or unused link'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'http://localhost:3000');
    await t.tap(find.text('Verify'));
    await t.pumpAndSettle();
    expect(find.textContaining('browser address'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    await t.tap(find.text('Verify'));
    await t.pumpAndSettle();
    expect(find.textContaining('already used'), findsOneWidget);
    await t.pump(const Duration(seconds: 61));
    await t.tap(find.text('Request another link'));
    await t.pumpAndSettle();
    repo.limited = true;
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(find.textContaining('Too many requests'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await t.pumpWidget(const SizedBox());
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
                          venues: [
                            Place.fromJson({'id':'1','name':'River','area':'A','category':'cafe','type_label':'Cafe'}),
                            Place.fromJson({'id':'2','name':'Garden','area':'B','category':'cafe','type_label':'Cafe'})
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
