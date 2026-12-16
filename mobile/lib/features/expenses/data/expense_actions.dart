import '../../../core/models/expense.dart';

/// What the expense detail offers for an expense.
enum ExpenseActions {
  /// My personal manual or bank expense: Düzenle and Sil.
  editAndDelete,

  /// My personal receipt expense, or a group expense I paid or entered:
  /// Sil only.
  delete,

  /// A paid bill's expense: undone in Faturalar ([billExpenseInfo]).
  billInfo,

  /// A recurring item's expense ([recurringExpenseInfo]).
  recurringInfo,

  /// A group expense someone else paid and entered: nothing (only the
  /// payer or the creator deletes).
  none,
}

const billExpenseInfo = 'Faturalar\'dan "Geri al" ile geri alabilirsin.';
const recurringExpenseInfo =
    'Tekrarlanan gider. Durdurmak için Faturalar › Tekrarlanan giderler.';

/// The same rules as delete_expense (0018, 0023), so the app never offers
/// what the server refuses.
ExpenseActions expenseActions(Expense expense, String? myId) {
  if (expense.billId != null) return ExpenseActions.billInfo;
  if (expense.recurringId != null) return ExpenseActions.recurringInfo;
  if (expense.groupId != null) {
    final mine =
        myId != null && (expense.paidBy == myId || expense.createdBy == myId);
    return mine ? ExpenseActions.delete : ExpenseActions.none;
  }
  // A receipt expense is its receipt's items: deleted, not edited.
  if (expense.source == ExpenseSource.receipt) return ExpenseActions.delete;
  return ExpenseActions.editAndDelete;
}

/// Whether a delete can be undone with "Geri al" (saved again as a new
/// expense). Only for a plain personal expense: a receipt (its items,
/// photo, the other side) or a group expense (shares, balances) can't
/// simply be put back.
bool canUndoDelete(Expense expense) =>
    expense.groupId == null &&
    expense.receiptId == null &&
    expense.billId == null &&
    expense.recurringId == null &&
    expense.source != ExpenseSource.receipt;
