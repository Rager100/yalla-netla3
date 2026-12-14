import 'package:flutter/foundation.dart';

import 'package:yalla_netla3/l10n/en.dart';

/// The app's two languages. Arabic text in the code is the key; English comes
/// from [en] and falls back to the Arabic when a line has no translation yet.
enum AppLanguage { ar, en }

/// The user's choice in Settings → Language. Saved on the device.
final language = ValueNotifier<AppLanguage>(AppLanguage.ar);

bool get isEn => language.value == AppLanguage.en;

/// Translates a fixed line.
String tr(String ar) => isEn ? (en[ar] ?? ar) : ar;

/// Translates a line with values in it: `trf('{0} نقطة', [n])`.
String trf(String ar, List<Object?> args) {
  var s = isEn ? (en[ar] ?? ar) : ar;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}
