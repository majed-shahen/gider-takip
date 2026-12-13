import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense_category.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/budget_limit.dart';
import '../data/budget_progress.dart';
import '../data/budget_repository.dart';
import '../../../core/providers/today_provider.dart';

/// Where the limits are stored. Tests override this with a fake.
final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => SupabaseBudgetRepository(
    Supabase.instance.client,
    ref.watch(categoryLookupProvider),
  ),
);

/// The signed-in user's category limits from public.budget_limits, one per
/// category. New users have none. Every change is saved first; the list
/// changes only after the database confirms. Methods throw if saving fails.
class BudgetLimitsNotifier extends AsyncNotifier<List<BudgetLimit>> {
  BudgetRepository get _repo => ref.read(budgetRepositoryProvider);

  @override
  Future<List<BudgetLimit>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    return _repo.fetch(session.$1);
  }

  List<BudgetLimit> get _current => state.value ?? const [];

  /// Adds a limit, or replaces the existing one for that category (keeping
  /// its place in the list).
  Future<void> upsert(BudgetLimit limit) async {
    final userId = ref.read(authProvider)?.id;
    if (userId == null) return;
    await _repo.upsert(userId, limit);
    final exists = _current.any((l) => l.category == limit.category);
    state = AsyncData(
      exists
          ? [for (final l in _current) l.category == limit.category ? limit : l]
          : [..._current, limit],
    );
  }

  Future<void> remove(ExpenseCategory category) async {
    final userId = ref.read(authProvider)?.id;
    if (userId == null) return;
    await _repo.remove(userId, category);
    state = AsyncData([..._current.where((l) => l.category != category)]);
  }
}

final budgetLimitsProvider =
    AsyncNotifierProvider<BudgetLimitsNotifier, List<BudgetLimit>>(
      BudgetLimitsNotifier.new,
    );

/// The loaded limits, or an empty list while loading / after an error.
/// For the derived numbers; the Budget screen shows the state itself.
final loadedBudgetLimitsProvider = Provider<List<BudgetLimit>>(
  (ref) => ref.watch(budgetLimitsProvider).value ?? const [],
);

/// This month's spending against each limit. Updates when expenses change.
final budgetProgressProvider = Provider<List<CategoryBudget>>(
  (ref) => computeBudgetProgress(
    ref.watch(loadedBudgetLimitsProvider),
    ref.watch(loadedExpensesProvider),
    ref.watch(todayProvider),
  ),
);

final budgetAlertProvider = Provider<BudgetAlert?>(
  (ref) =>
      budgetAlert(ref.watch(budgetProgressProvider), ref.watch(todayProvider)),
);
