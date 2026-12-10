import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/debug_log.dart';
import 'budget_limit.dart';

/// Reads and writes the signed-in user's category limits. The app uses
/// [SupabaseBudgetRepository]; tests use a fake. Methods throw on error;
/// the original error is logged in debug builds.
abstract class BudgetRepository {
  /// The user's limits, oldest first (so the list order stays stable).
  Future<List<BudgetLimit>> fetch(String userId);

  /// Adds the limit, or changes the amount of the existing one for that
  /// category (one limit per category).
  Future<void> upsert(String userId, BudgetLimit limit);

  Future<void> remove(String userId, ExpenseCategory category);
}

/// public.budget_limits via PostgREST. Primary key (user_id, category_id);
/// RLS (0004_rls.sql) lets a user reach only their own rows.
class SupabaseBudgetRepository implements BudgetRepository {
  SupabaseBudgetRepository(this._db, this._categories);

  final SupabaseClient _db;
  final CategoryLookup _categories;

  static const _table = 'budget_limits';

  @override
  Future<List<BudgetLimit>> fetch(String userId) =>
      logErrors('BudgetRepository.fetch', () async {
        final rows = await _db
            .from(_table)
            .select('limit_kurus, categories(key)')
            .eq('user_id', userId)
            .order('created_at');
        return [for (final row in rows) budgetLimitFromRow(row)];
      });

  @override
  Future<void> upsert(String userId, BudgetLimit limit) =>
      logErrors('BudgetRepository.upsert', () async {
        // On conflict only limit_kurus changes; created_at stays, so an
        // edited limit keeps its place in the list.
        await _db.from(_table).upsert({
          'user_id': userId,
          'category_id': await _categories.idFor(limit.category),
          'limit_kurus': limit.limitKurus,
        }, onConflict: 'user_id,category_id');
      });

  @override
  Future<void> remove(String userId, ExpenseCategory category) =>
      logErrors('BudgetRepository.remove', () async {
        await _db
            .from(_table)
            .delete()
            .eq('user_id', userId)
            .eq('category_id', await _categories.idFor(category));
      });
}

BudgetLimit budgetLimitFromRow(Map<String, dynamic> row) {
  final category = row['categories'] as Map<String, dynamic>?;
  return BudgetLimit(
    category: ExpenseCategory.fromKey(category?['key'] as String?),
    limitKurus: row['limit_kurus'] as int,
  );
}
