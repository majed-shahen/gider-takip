import '../../../core/models/expense.dart';

/// "Bu harcama zaten kayıtlı olabilir": one of my expenses (manual, receipt
/// or bank) with the same amount on the same day. For a shared expense both
/// the whole amount (what the card paid) and my part are compared. Null
/// when there is none.
Expense? findBankDuplicate({
  required int amountKurus,
  required DateTime occurredAt,
  required List<Expense> expenses,
}) {
  for (final e in expenses) {
    if ((e.amountKurus == amountKurus || e.myAmountKurus == amountKurus) &&
        e.date.year == occurredAt.year &&
        e.date.month == occurredAt.month &&
        e.date.day == occurredAt.day) {
      return e;
    }
  }
  return null;
}
