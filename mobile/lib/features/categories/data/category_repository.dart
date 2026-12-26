import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/l10n/l10n.dart';

/// The signed-in user's custom categories (task 39). The app uses
/// [SupabaseCategoryRepository]; tests use a fake. Methods throw on error.
abstract class CategoryRepository {
  /// My custom categories, oldest first.
  Future<List<ExpenseCategory>> fetchCustom(String userId);

  /// Creates ([id] null) or edits a custom category; returns it as saved.
  Future<ExpenseCategory> save({
    String? id,
    required String name,
    required String iconName,
    required String colorName,
  });

  /// How many of my expenses are in the category (for the delete warning).
  Future<int> countExpenses(String categoryId);

  /// Deletes it; its expenses, items and recurring expenses move to Diğer.
  /// Returns how many expenses moved.
  Future<int> delete(String categoryId);
}

/// public.categories: read through RLS, written only through the RPCs
/// save_category() / delete_category() (0020).
class SupabaseCategoryRepository implements CategoryRepository {
  SupabaseCategoryRepository(this._db);

  final SupabaseClient _db;

  @override
  Future<List<ExpenseCategory>> fetchCustom(String userId) =>
      logErrors('CategoryRepository.fetchCustom', () async {
        final rows = await _db
            .from('categories')
            .select('id, key, name, icon, color')
            .eq('user_id', userId)
            .order('created_at');
        return [for (final row in rows) ExpenseCategory.fromRow(row)];
      });

  @override
  Future<ExpenseCategory> save({
    String? id,
    required String name,
    required String iconName,
    required String colorName,
  }) => logErrors('CategoryRepository.save', () async {
    final savedId = await _db.rpc<String>(
      'save_category',
      params: {
        'p_id': id,
        'p_name': name,
        'p_icon': iconName,
        'p_color': colorName,
      },
    );
    return ExpenseCategory.custom(
      id: savedId,
      name: name.trim(),
      iconName: iconName,
      colorName: colorName,
    );
  });

  @override
  Future<int> countExpenses(String categoryId) =>
      logErrors('CategoryRepository.countExpenses', () async {
        final result = await _db
            .from('expenses')
            .select('id')
            .eq('category_id', categoryId)
            .count(CountOption.exact);
        return result.count;
      });

  @override
  Future<int> delete(String categoryId) =>
      logErrors('CategoryRepository.delete', () async {
        return await _db.rpc<int>(
          'delete_category',
          params: {'p_id': categoryId},
        );
      });
}

/// Message for a failed category save: a taken name has its own text.
String categorySaveErrorFor(Object error) =>
    error.toString().contains('category_name_taken')
    ? currentL10n.categoryNameTaken
    : saveErrorMessageFor(error);
