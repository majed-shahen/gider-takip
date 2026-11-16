import 'bill.dart';

class BillsSummary {
  const BillsSummary({
    required this.fixedTotalKurus,
    required this.pendingKurus,
  });

  /// Bills due this month + every recurring expense.
  final int fixedTotalKurus;

  /// Every unpaid bill (including overdue ones from earlier months).
  final int pendingKurus;
}

BillsSummary summarizeBills(
  List<Bill> bills,
  List<RecurringExpense> recurring,
  DateTime today,
) {
  final billsThisMonth = bills
      .where(
        (b) => b.dueDate.year == today.year && b.dueDate.month == today.month,
      )
      .fold(0, (sum, b) => sum + b.amountKurus);
  final recurringTotal = recurring.fold(0, (sum, r) => sum + r.amountKurus);
  final pending = bills
      .where((b) => !b.isPaid)
      .fold(0, (sum, b) => sum + b.amountKurus);

  return BillsSummary(
    fixedTotalKurus: billsThisMonth + recurringTotal,
    pendingKurus: pending,
  );
}
