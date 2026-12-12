import '../../../core/models/bill_type.dart';

/// What scan-receipt read from a utility bill (task 32). Every field can be
/// missing; the user fixes it on "Faturayı kontrol et".
///
/// Privacy: the function never returns a subscriber / installation number,
/// address, name or ID number, and this class has no place for one.
class ScannedBill {
  const ScannedBill({
    required this.type,
    this.company,
    this.amountKurus,
    this.dueDate,
    this.periodMonth,
  });

  final BillType type;

  /// The provider's brand ("CK Enerji", "İGDAŞ"); null when not read.
  final String? company;

  /// "Ödenecek tutar" in kuruş; null when not read.
  final int? amountKurus;

  /// "Son ödeme tarihi" (a date, local midnight); null when not read.
  final DateTime? dueDate;

  /// The month the bill is for, as its 1st day; null when not read.
  final DateTime? periodMonth;

  /// The `bill` object of the function's answer. Throws [FormatException]
  /// when it doesn't fit (handled like a failed scan).
  factory ScannedBill.fromJson(Map<String, dynamic> json) {
    final amount = json['amount_kurus'];
    if (amount != null && (amount is! int || amount <= 0)) {
      throw FormatException('Bad bill amount: $amount');
    }
    final company = (json['company'] as String?)?.trim();
    return ScannedBill(
      type: BillType.fromName(json['bill_type'] as String?) ?? BillType.diger,
      company: company == null || company.isEmpty ? null : company,
      amountKurus: amount as int?,
      dueDate: _date(json['due_date']),
      periodMonth: switch (_date(json['period_month'])) {
        final DateTime d => DateTime(d.year, d.month),
        null => null,
      },
    );
  }

  /// "2026-11-28" → local midnight of that day; null for null.
  static DateTime? _date(Object? value) {
    if (value == null) return null;
    if (value is! String) throw FormatException('Bad date: $value');
    final d = DateTime.parse(value);
    return DateTime(d.year, d.month, d.day);
  }
}
