import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

void main() {
  for (final lang in AppLanguage.values) {
    testWidgets('report content in $lang', (tester) async {
      language.value = lang;
      (String, String)? result;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (c) => TextButton(
                      onPressed: () async {
                        result = await showAppSheet<(String, String)>(c,
                            title: tr('إبلاغ'),
                            builder: (_) => const ReportForm());
                      },
                      child: const Text('show'))))));
      await tester.tap(find.text('show'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      await tester.tap(find.text(isEn ? 'Offensive content' : 'محتوى مسيء'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '  test  ');
      await tester.tap(find.text(isEn ? 'Submit report' : 'إرسال البلاغ'));
      await tester.pumpAndSettle();
      expect(result, ('offensive', 'test'));
    });
  }
}
