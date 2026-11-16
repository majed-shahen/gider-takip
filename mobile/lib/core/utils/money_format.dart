import 'package:flutter/services.dart';

// Money is always an int in kuruş (₺183,40 = 18340). See CLAUDE.md.

/// Formats kuruş as Turkish lira: `₺8.320,00`, `₺22.000`, `-₺183,40`.
/// Uses integer math only.
String formatKurus(int kurus, {bool showDecimals = true}) {
  final abs = kurus.abs();
  final whole = (abs ~/ 100).toString();

  // Group the lira part in threes with "." as the thousands separator.
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write('.');
    grouped.write(whole[i]);
  }

  final fraction = showDecimals
      ? ',${(abs % 100).toString().padLeft(2, '0')}'
      : '';
  final sign = kurus < 0 ? '-' : '';
  return '$sign₺$grouped$fraction';
}

/// Like [formatKurus] but hides ",00": `₺9.115`, `₺183,40`.
String formatKurusCompact(int kurus) =>
    formatKurus(kurus, showDecimals: kurus % 100 != 0);

/// Reads the kuruş value from any text by keeping only its digits:
/// `₺183,40` → 18340, `''` → 0.
int parseKurus(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? 0 : int.parse(digits);
}

/// Amount input where digits shift in from the right, like banking apps:
/// typing 1, 8, 3, 4, 0 shows `₺1,00` … `₺183,40`.
class KurusInputFormatter extends TextInputFormatter {
  /// ₺9.999.999,99. Keeps the value well inside int range.
  static const int maxKurus = 999999999;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final kurus = parseKurus(newValue.text);
    if (kurus > maxKurus) return oldValue;

    final text = formatKurus(kurus);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
