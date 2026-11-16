import '../../../core/models/expense_category.dart';

/// A monthly spending limit for one category.
class BudgetLimit {
  const BudgetLimit({required this.category, required this.limitKurus})
    : assert(limitKurus > 0);

  final ExpenseCategory category;

  /// In kuruş.
  final int limitKurus;
}

/// Seed limits from docs/design/screens/Budget.dc.html, in mockup order.
const sampleBudgetLimits = [
  BudgetLimit(category: ExpenseCategory.market, limitKurus: 400000),
  BudgetLimit(category: ExpenseCategory.yemeIcme, limitKurus: 150000),
  BudgetLimit(category: ExpenseCategory.eglence, limitKurus: 60000),
  BudgetLimit(category: ExpenseCategory.ulasim, limitKurus: 80000),
];
