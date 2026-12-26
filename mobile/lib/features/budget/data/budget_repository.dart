import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/debug_log.dart';
import 'budget_limit.dart';
import '../../../core/l10n/l10n.dart';

/// Reads and writes the signed-in user's limits. The app uses
/// [SupabaseBudgetRepository]; tests use a fake. Methods throw on error;
/// the original error is logged in debug builds.
abstract class BudgetRepository {
  /// The user's limits, oldest first (so the list order stays stable).
  Future<List<BudgetLimit>> fetch(String userId);

  /// Creates ([BudgetLimit.id] empty) or edits a limit: amount, name and
  /// categories. Returns its id. Fails when a category is already in
  /// another limit (category_already_limited).
  Future<String> save(String userId, BudgetLimit limit);

  Future<void> remove(String userId, String limitId);
}

/// public.budgets + budget_categories (0020). Read and deleted through
/// RLS (owner only); written only through save_budget().
class SupabaseBudgetRepository implements BudgetRepository {
  SupabaseBudgetRepository(this._db, this._categories);

  final SupabaseClient _db;
  final CategoryLookup _categories;

  @override
  Future<List<BudgetLimit>> fetch(String userId) =>
      logErrors('BudgetRepository.fetch', () async {
        final rows = await _db
            .from('budgets')
            .select('id, name, limit_kurus, budget_categories($categoryEmbed)')
            .eq('user_id', userId)
            .order('created_at');
        return [for (final row in rows) budgetLimitFromRow(row)];
      });

  @override
  Future<String> save(String userId, BudgetLimit limit) =>
      logErrors('BudgetRepository.save', () async {
        return await _db.rpc<String>(
          'save_budget',
          params: {
            'p_id': limit.id.isEmpty ? null : limit.id,
            'p_name': limit.name,
            'p_limit_kurus': limit.limitKurus,
            'p_category_ids': [
              for (final c in limit.categories) await _categories.idFor(c),
            ],
          },
        );
      });

  @override
  Future<void> remove(String userId, String limitId) =>
      logErrors('BudgetRepository.remove', () async {
        await _db
            .from('budgets')
            .delete()
            .eq('user_id', userId)
            .eq('id', limitId);
      });
}

/// A budgets row with embedded `budget_categories(categories(…))`.
BudgetLimit budgetLimitFromRow(Map<String, dynamic> row) {
  final links = row['budget_categories'] as List<dynamic>? ?? const [];
  return BudgetLimit(
    id: row['id'] as String,
    name: row['name'] as String?,
    categories: sortCategories([
      for (final link in links)
        ExpenseCategory.fromRow(
          (link as Map<String, dynamic>)['categories'] as Map<String, dynamic>?,
        ),
    ]),
    limitKurus: row['limit_kurus'] as int,
  );
}

/// Message for a failed limit save: a category already in another limit
/// has its own text (someone else's device may have added it meanwhile).
String budgetSaveErrorFor(Object error) =>
    error.toString().contains('category_already_limited')
    ? currentL10n.budgetCategoryTaken
    : saveErrorMessageFor(error);
