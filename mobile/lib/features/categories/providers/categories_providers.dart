import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/expense_category.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/category_repository.dart';

/// Where custom categories are stored. Tests override this with a fake.
final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => SupabaseCategoryRepository(Supabase.instance.client),
);

/// The signed-in user's custom categories. Every change is saved first;
/// the list changes only after the database confirms.
class CustomCategoriesNotifier extends AsyncNotifier<List<ExpenseCategory>> {
  CategoryRepository get _repo => ref.read(categoryRepositoryProvider);

  @override
  Future<List<ExpenseCategory>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    return _repo.fetchCustom(session.$1);
  }

  List<ExpenseCategory> get _current => state.value ?? const [];

  /// Creates ([existing] null) or edits a category; returns it as saved.
  Future<ExpenseCategory> save({
    ExpenseCategory? existing,
    required String name,
    required String iconName,
    required String colorName,
  }) async {
    final saved = await _repo.save(
      id: existing?.id,
      name: name,
      iconName: iconName,
      colorName: colorName,
    );
    state = AsyncData(
      existing == null
          ? [..._current, saved]
          : [for (final c in _current) c == saved ? saved : c],
    );
    return saved;
  }

  /// Deletes [category]; returns how many expenses moved to Diğer. The
  /// caller reloads the expenses and limits that used it.
  Future<int> remove(ExpenseCategory category) async {
    final moved = await _repo.delete(category.id!);
    state = AsyncData([..._current.where((c) => c != category)]);
    return moved;
  }
}

final customCategoriesProvider =
    AsyncNotifierProvider<CustomCategoriesNotifier, List<ExpenseCategory>>(
      CustomCategoriesNotifier.new,
    );

/// The loaded custom categories, or an empty list while loading / after an
/// error (the chip lists then show only the built-ins).
final loadedCustomCategoriesProvider = Provider<List<ExpenseCategory>>(
  (ref) => ref.watch(customCategoriesProvider).value ?? const [],
);
