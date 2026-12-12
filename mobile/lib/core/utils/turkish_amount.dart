// Turning printed Turkish amounts ("105,00TL", "1.234,50") into kuruş.
// A line-by-line port of supabase/functions/scan-receipt/amounts.ts, so a
// bank SMS and a scanned receipt read amounts with the same rules.

/// Highest amount accepted: ₺10.000.000,00 (the app's AmountEntry limit).
const maxAmountKurus = 1000000000;

final _decimal = RegExp(r'^(.*?)([.,])(\d{1,2})$');
final _plainDigits = RegExp(r'^\d+$');
final _groupedThousands = RegExp(r'^\d{1,3}([.,]\d{3})+$');

/// "38,50" → 3850, "1.234,50" → 123450, "₺38,5" → 3850, "38" → 3800.
///
/// - Turkish format: "." thousands, "," decimals ("1.234,50").
/// - A dot followed by 1–2 digits at the end is a decimal too ("38.50").
/// - "1.234" (3 digits after the dot) is thousands: ₺1.234,00.
/// - Spaces, "*", "₺", "TL", "TRY" are ignored; a leading "-" or "+" is
///   dropped.
///
/// Returns null for empty or unreadable text, or above [maxAmountKurus].
int? parseTurkishAmount(String? text) {
  if (text == null) return null;
  final s = text
      .replaceAll(RegExp('₺|TL|TRY', caseSensitive: false), '')
      .replaceAll(RegExp(r'[*\s ]'), '')
      .replaceFirst(RegExp('^[-+−]'), '');
  if (!RegExp(r'^[0-9.,]+$').hasMatch(s) || !RegExp('[0-9]').hasMatch(s)) {
    return null;
  }

  // The decimal part: a "," or "." with 1–2 digits at the very end.
  final decimal = _decimal.firstMatch(s);
  final liraText = decimal != null ? decimal.group(1)! : s;
  final kurusText = decimal != null ? decimal.group(3)!.padRight(2, '0') : '00';
  // The thousands mark can't be the decimal mark too ("12,345,6").
  if (decimal != null && liraText.contains(decimal.group(2)!)) return null;

  // Lira: plain digits, or groups of 3 split by "." or "," ("1.234.567").
  final lira = liraText.isEmpty ? '0' : liraText;
  if (!_plainDigits.hasMatch(lira) && !_groupedThousands.hasMatch(lira)) {
    return null;
  }

  final liraDigits = lira.replaceAll(RegExp('[.,]'), '');
  // More digits than the limit can have: too big (and no int overflow).
  if (liraDigits.length > 12) return null;
  final value = int.parse(liraDigits) * 100 + int.parse(kurusText);
  return value > maxAmountKurus ? null : value;
}
