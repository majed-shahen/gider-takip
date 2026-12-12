import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/text_utils.dart';
import 'bill.dart';

/// A bill already saved that looks like [candidate]: the same type,
/// company (ignoring case and spaces), period and amount. Null when there
/// is none. Bills without a company or period match only bills without one
/// too (so a manual bill never blocks a scanned one by accident).
Bill? findDuplicateBill(Iterable<Bill> bills, Bill candidate) {
  for (final b in bills) {
    if (b.id == candidate.id) continue;
    if (b.type == candidate.type &&
        b.amountKurus == candidate.amountKurus &&
        _company(b.company) == _company(candidate.company) &&
        _samePeriod(b.periodMonth, candidate.periodMonth)) {
      return b;
    }
  }
  return null;
}

/// "Elektrik · CK Enerji · Kasım 2026 · ₺412,30" (parts that are known).
String billSummary(Bill bill) {
  final company = bill.company;
  final period = bill.periodMonth;
  return [
    bill.type.label,
    ?company,
    if (period != null) formatTrMonth(period),
    formatKurus(bill.amountKurus),
  ].join(' · ');
}

String? _company(String? name) {
  if (name == null) return null;
  final text = trLower(name.trim().replaceAll(RegExp(r'\s+'), ' '));
  return text.isEmpty ? null : text;
}

bool _samePeriod(DateTime? a, DateTime? b) =>
    a == null || b == null ? a == b : a.year == b.year && a.month == b.month;
