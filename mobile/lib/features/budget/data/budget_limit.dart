import '../../../core/models/expense_category.dart';

/// A monthly spending limit for one category.
class BudgetLimit {
  const BudgetLimit({required this.category, required this.limitKurus})
    : assert(limitKurus > 0);

  final ExpenseCategory category;

  /// In kuruş.
  final int limitKurus;
}
