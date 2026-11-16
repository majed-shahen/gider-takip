import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/expense.dart';
import '../../bills/data/bill.dart';
import '../../bills/data/recurring_logic.dart';
import '../../bills/providers/bills_providers.dart';
import '../data/sample_expenses.dart';

/// All of the user's expenses, newest first.
///
/// In memory for now. When Supabase is added only the bodies of these
/// methods change; screens keep using this provider the same way.
class ExpensesNotifier extends Notifier<List<Expense>> {
  @override
  List<Expense> build() {
    final now = DateTime.now();
    final expenses = buildSampleExpenses(now);
    // Generate this month's recurring expenses (rent...) that are missing.
    // The recurring provider does not depend on this one, so no cycle.
    final missing = missingRecurringExpenses(
      ref.read(recurringExpensesProvider),
      expenses,
      now,
    );
    return missing.fold(expenses, _inserted);
  }

  /// Inserts [expense] keeping the list sorted by date (newest first).
  /// Among expenses on the same day, the one added last comes first.
  void add(Expense expense) => state = _inserted(state, expense);

  void removeWhere(bool Function(Expense) test) =>
      state = [...state]..removeWhere(test);

  /// Adds this month's expense for each recurring item that is due and does
  /// not have one yet. Never creates duplicates.
  void syncRecurring(List<RecurringExpense> recurring, DateTime today) {
    for (final e in missingRecurringExpenses(recurring, state, today)) {
      add(e);
    }
  }

  static List<Expense> _inserted(List<Expense> list, Expense expense) {
    final day = _dayOf(expense.date);
    final index = list.indexWhere((e) => !_dayOf(e.date).isAfter(day));
    return [...list]..insert(index == -1 ? list.length : index, expense);
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
}

final expensesProvider = NotifierProvider<ExpensesNotifier, List<Expense>>(
  ExpensesNotifier.new,
);

/// Total spent this month, in kuruş.
final monthlySpentProvider = Provider<int>((ref) {
  final now = DateTime.now();
  return ref
      .watch(expensesProvider)
      .where((e) => e.date.year == now.year && e.date.month == now.month)
      .fold(0, (sum, e) => sum + e.amountKurus);
});

/// Monthly income in kuruş (₺22.000). Static until the income feature exists.
final monthlyIncomeProvider = Provider<int>((ref) => 2200000);
