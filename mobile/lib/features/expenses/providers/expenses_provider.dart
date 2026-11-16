import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/expense.dart';
import '../data/sample_expenses.dart';

/// All of the user's expenses, newest first.
///
/// In memory for now. When Supabase is added only the bodies of [build] and
/// [add] change; screens keep using this provider the same way.
class ExpensesNotifier extends Notifier<List<Expense>> {
  @override
  List<Expense> build() => buildSampleExpenses(DateTime.now());

  /// Inserts [expense] keeping the list sorted by date (newest first).
  /// Among expenses on the same day, the one added last comes first.
  void add(Expense expense) {
    final day = _dayOf(expense.date);
    final index = state.indexWhere((e) => !_dayOf(e.date).isAfter(day));
    state = [...state]..insert(index == -1 ? state.length : index, expense);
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
