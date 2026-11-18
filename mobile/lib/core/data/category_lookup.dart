import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/expense_category.dart';
import '../utils/debug_log.dart';

/// One cache for the whole app (expenses and bills repositories share it).
final categoryLookupProvider = Provider<CategoryLookup>(
  (ref) => CategoryLookup(Supabase.instance.client),
);

/// Maps the Dart [ExpenseCategory] enum to public.categories ids.
///
/// The built-in categories (seeded in 0006_seed.sql, `user_id is null`) are
/// loaded once and cached; their `key` is the enum name. Reading rows goes
/// the other way with [ExpenseCategory.fromKey].
class CategoryLookup {
  CategoryLookup(this._db);

  final SupabaseClient _db;
  Future<Map<String, String>>? _idsByKey;

  /// The database id of [category]. Throws if it isn't seeded.
  Future<String> idFor(ExpenseCategory category) async {
    final ids = await (_idsByKey ??= _load());
    final id = ids[category.key];
    if (id == null) {
      throw StateError(
        'Category "${category.key}" missing in public.categories',
      );
    }
    return id;
  }

  Future<Map<String, String>> _load() async {
    try {
      final rows = await logErrors(
        'CategoryLookup',
        () =>
            _db.from('categories').select('id, key').isFilter('user_id', null),
      );
      return {
        for (final row in rows) row['key'] as String: row['id'] as String,
      };
    } catch (_) {
      // Don't cache a failure: the next call tries again.
      _idsByKey = null;
      rethrow;
    }
  }
}
