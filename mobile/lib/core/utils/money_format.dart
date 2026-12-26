// Money is always an int in kuruş (₺183,40 = 18340). See CLAUDE.md.

import '../l10n/app_language.dart';

/// Formats kuruş as lira in the app's language (task 51): Turkish
/// `₺8.320,00`, `₺22.000`, `-₺183,40`; English `₺8,320.00`, `-₺183.40`.
/// Uses integer math only. [language] defaults to [appLanguage].
String formatKurus(
  int kurus, {
  bool showDecimals = true,
  AppLanguage? language,
}) {
  final english = (language ?? appLanguage) == AppLanguage.en;
  final thousands = english ? ',' : '.';
  final decimal = english ? '.' : ',';
  final abs = kurus.abs();
  final whole = (abs ~/ 100).toString();

  // Group the lira part in threes.
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(thousands);
    grouped.write(whole[i]);
  }

  final fraction = showDecimals
      ? '$decimal${(abs % 100).toString().padLeft(2, '0')}'
      : '';
  final sign = kurus < 0 ? '-' : '';
  return '$sign₺$grouped$fraction';
}

/// The decimal mark of the app's language: "," in Turkish, "." in English.
/// The amount field shows it between lira and kuruş.
String get decimalSeparator => appLanguage == AppLanguage.en ? '.' : ',';

/// Like [formatKurus] but hides ",00": `₺9.115`, `₺183,40`.
String formatKurusCompact(int kurus, {AppLanguage? language}) =>
    formatKurus(kurus, showDecimals: kurus % 100 != 0, language: language);

/// Reads the kuruş value from any text by keeping only its digits:
/// `₺183,40` → 18340, `''` → 0.
int parseKurus(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? 0 : int.parse(digits);
}
