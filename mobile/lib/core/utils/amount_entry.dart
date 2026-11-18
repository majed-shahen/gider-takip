import 'money_format.dart';

/// Which part of the amount the keyboard is typing into.
enum AmountZone { lira, kurus }

/// The state of a bank-transfer style amount entry: a lira part and a
/// separate kuruş part, like "₺50,25". Pure and immutable, so every rule is
/// unit-tested without widgets (test/amount_entry_test.dart).
///
/// * Digits go to the active zone. Lira: 5 → ₺5, 5, 0 → ₺50 (no leading
///   zeros). Kuruş: at most 2 digits.
/// * A typed kuruş digit means tenths: ",2" is 20 kuruş (₺50,2 = ₺50,20),
///   ",25" is 25.
/// * Money is always int kuruş ([kurus]); never double.
class AmountEntry {
  const AmountEntry({
    this.lira = 0,
    this.kurusDigits = '',
    this.zone = AmountZone.lira,
  }) : assert(kurusDigits.length <= 2);

  /// ₺10.000.000,00 — the largest amount that can be entered.
  static const int maxKurus = 1000000000;

  final int lira;

  /// The kuruş digits typed so far: '', '2' or '25'.
  final String kurusDigits;

  final AmountZone zone;

  /// Starts from an existing value, e.g. 2200000 → ₺22.000 (",00" untouched),
  /// 18340 → ₺183,40.
  factory AmountEntry.fromKurus(int kurus) {
    final rest = kurus % 100;
    return AmountEntry(
      lira: kurus ~/ 100,
      kurusDigits: rest == 0 ? '' : rest.toString().padLeft(2, '0'),
    );
  }

  /// The value in kuruş: ₺50,25 → 5025, ₺50,2 → 5020.
  int get kurus => lira * 100 + _kurusValue(kurusDigits);

  static int _kurusValue(String digits) => switch (digits.length) {
    0 => 0,
    1 => int.parse(digits) * 10,
    _ => int.parse(digits),
  };

  /// "5.000" — the lira part with "." thousands separators.
  String get liraText =>
      formatKurus(lira * 100, showDecimals: false).substring(1);

  /// How many kuruş positions are still empty (shown as grey "0"s).
  int get kurusPlaceholders => 2 - kurusDigits.length;

  AmountEntry _copy({int? lira, String? kurusDigits, AmountZone? zone}) =>
      AmountEntry(
        lira: lira ?? this.lira,
        kurusDigits: kurusDigits ?? this.kurusDigits,
        zone: zone ?? this.zone,
      );

  /// Adds [digit] (0–9) to the active zone. Ignored if the kuruş part is
  /// full or the amount would go above [maxKurus].
  AmountEntry typeDigit(int digit) {
    assert(digit >= 0 && digit <= 9);
    switch (zone) {
      case AmountZone.lira:
        // 0 then 0 stays 0: no leading zeros.
        final next = _copy(lira: lira * 10 + digit);
        return next.kurus > maxKurus ? this : next;
      case AmountZone.kurus:
        if (kurusDigits.length == 2) return this;
        final next = _copy(kurusDigits: '$kurusDigits$digit');
        return next.kurus > maxKurus ? this : next;
    }
  }

  /// The comma / dot key: continue in the kuruş zone.
  AmountEntry typeSeparator() => select(AmountZone.kurus);

  /// Deletes in the active zone. In the kuruş zone with nothing left to
  /// delete, it moves back to the lira zone (deleting nothing).
  AmountEntry backspace() => switch (zone) {
    AmountZone.lira => _copy(lira: lira ~/ 10),
    AmountZone.kurus when kurusDigits.isEmpty => select(AmountZone.lira),
    AmountZone.kurus => _copy(
      kurusDigits: kurusDigits.substring(0, kurusDigits.length - 1),
    ),
  };

  /// Moves the caret to [zone] (a tap on that part).
  AmountEntry select(AmountZone zone) => _copy(zone: zone);
}
