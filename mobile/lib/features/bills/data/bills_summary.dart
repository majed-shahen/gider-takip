import 'bill.dart';

class BillsSummary {
  const BillsSummary({
    required this.fixedTotalKurus,
    required this.pendingKurus,
  });

  /// Bills due this month + every recurring expense (my part of them).
  final int fixedTotalKurus;

  /// Every unpaid bill (including overdue ones from earlier months).
  final int pendingKurus;
}

/// [myPart]: what a bill costs me (my share of a group bill); the whole
/// amount by default.
BillsSummary summarizeBills(
  List<Bill> bills,
  List<RecurringExpense> recurring,
  DateTime today, {
  int Function(Bill bill)? myPart,
}) {
  final part = myPart ?? (Bill b) => b.amountKurus;
  final billsThisMonth = bills
      .where(
        (b) => b.dueDate.year == today.year && b.dueDate.month == today.month,
      )
      .fold(0, (sum, b) => sum + part(b));
  final recurringTotal = recurring.fold(0, (sum, r) => sum + r.amountKurus);
  final pending = bills
      .where((b) => !b.isPaid)
      .fold(0, (sum, b) => sum + part(b));

  return BillsSummary(
    fixedTotalKurus: billsThisMonth + recurringTotal,
    pendingKurus: pending,
  );
}
