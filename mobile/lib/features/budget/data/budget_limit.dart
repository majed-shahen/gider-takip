import '../../../core/models/expense_category.dart';

/// A monthly spending limit: one amount for one or more categories (task
/// 39). A category is in at most one limit (budget_categories' primary
/// key, 0020).
class BudgetLimit {
  const BudgetLimit({
    this.id = '',
    this.name,
    required this.categories,
    required this.limitKurus,
  }) : assert(limitKurus > 0);

  /// public.budgets id; empty for a limit that isn't saved yet.
  final String id;

  /// The name the user gave it; null → [displayName] lists the categories.
  final String? name;

  /// In [sortCategories] order, never empty.
  final List<ExpenseCategory> categories;

  /// In kuruş.
  final int limitKurus;

  /// The user's name, or the categories: "Market + Yeme-İçme".
  String get displayName => name ?? autoLimitName(categories);

  bool contains(ExpenseCategory category) => categories.contains(category);
}

/// "Market + Yeme-İçme": the default name of a limit.
String autoLimitName(List<ExpenseCategory> categories) =>
    categories.map((c) => c.label).join(' + ');

/// A stable order for a limit's categories (the database returns them in
/// any order): built-ins in their usual order, then custom ones by name.
List<ExpenseCategory> sortCategories(Iterable<ExpenseCategory> categories) {
  int rank(ExpenseCategory c) {
    final i = ExpenseCategory.builtIns.indexOf(c);
    return i < 0 ? ExpenseCategory.builtIns.length : i;
  }

  return [...categories]..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : a.label.compareTo(b.label);
  });
}
