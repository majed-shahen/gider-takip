import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/bill.dart';
import '../data/bills_summary.dart';
import '../data/recurring_logic.dart';
import '../data/sample_bills.dart';

// In memory for now, same pattern as expensesProvider: when Supabase is
// added only the bodies of these methods change.

class BillsNotifier extends Notifier<List<Bill>> {
  @override
  List<Bill> build() {
    // Reset for every user (see userSessionProvider).
    ref.watch(userSessionProvider);
    return buildSampleBills(DateTime.now());
  }

  void add(Bill bill) => state = [...state, bill];

  /// Marks the bill paid and records ONE expense for it, so Home and History
  /// update. Calling it again does not add a second expense.
  void markPaid(String billId) {
    final bill = _find(billId);
    if (bill == null || bill.isPaid) return;

    final now = DateTime.now();
    _replace(bill.copyWith(paidAt: now));

    final expenses = ref.read(expensesProvider.notifier);
    if (!ref.read(expensesProvider).any((e) => e.billId == billId)) {
      expenses.add(expenseForPaidBill(bill, now));
    }
  }

  /// Reverts [markPaid]: the bill is unpaid again and its expense is removed.
  void undoMarkPaid(String billId) {
    final bill = _find(billId);
    if (bill == null) return;

    _replace(bill.copyWith(paidAt: null));
    ref.read(expensesProvider.notifier).removeWhere((e) => e.billId == billId);
  }

  Bill? _find(String id) {
    for (final b in state) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _replace(Bill bill) =>
      state = [for (final b in state) b.id == bill.id ? bill : b];
}

class RecurringExpensesNotifier extends Notifier<List<RecurringExpense>> {
  @override
  List<RecurringExpense> build() {
    ref.watch(userSessionProvider);
    return sampleRecurringExpenses;
  }

  /// Adds [r] and, if its day has already come this month, creates this
  /// month's expense right away.
  void add(RecurringExpense r) {
    state = [...state, r];
    ref.read(expensesProvider.notifier).syncRecurring(state, DateTime.now());
  }
}

class BillRemindersNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool enabled) => state = enabled;
}

final billsProvider = NotifierProvider<BillsNotifier, List<Bill>>(
  BillsNotifier.new,
);

final recurringExpensesProvider =
    NotifierProvider<RecurringExpensesNotifier, List<RecurringExpense>>(
      RecurringExpensesNotifier.new,
    );

/// "Son ödeme günü hatırlat". UI state only; notifications come later.
final billRemindersProvider = NotifierProvider<BillRemindersNotifier, bool>(
  BillRemindersNotifier.new,
);

final billsSummaryProvider = Provider<BillsSummary>(
  (ref) => summarizeBills(
    ref.watch(billsProvider),
    ref.watch(recurringExpensesProvider),
    DateTime.now(),
  ),
);
