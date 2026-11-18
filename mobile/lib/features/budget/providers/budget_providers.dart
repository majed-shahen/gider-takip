import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/expense_category.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/budget_limit.dart';
import '../data/budget_progress.dart';

/// The user's category limits, one per category.
///
/// In memory for now, same pattern as expensesProvider: when Supabase is
/// added only the bodies of these methods change.
class BudgetLimitsNotifier extends Notifier<List<BudgetLimit>> {
  @override
  List<BudgetLimit> build() {
    // Reset for every user (see userSessionProvider).
    ref.watch(userSessionProvider);
    return sampleBudgetLimits;
  }

  /// Adds a limit, or replaces the existing one for that category (keeping
  /// its place in the list).
  void upsert(BudgetLimit limit) {
    final exists = state.any((l) => l.category == limit.category);
    state = exists
        ? [for (final l in state) l.category == limit.category ? limit : l]
        : [...state, limit];
  }

  void remove(ExpenseCategory category) =>
      state = [...state.where((l) => l.category != category)];
}

final budgetLimitsProvider =
    NotifierProvider<BudgetLimitsNotifier, List<BudgetLimit>>(
      BudgetLimitsNotifier.new,
    );

/// This month's spending against each limit. Updates when expenses change.
final budgetProgressProvider = Provider<List<CategoryBudget>>(
  (ref) => computeBudgetProgress(
    ref.watch(budgetLimitsProvider),
    ref.watch(loadedExpensesProvider),
    DateTime.now(),
  ),
);

final budgetAlertProvider = Provider<BudgetAlert?>(
  (ref) => budgetAlert(ref.watch(budgetProgressProvider), DateTime.now()),
);
