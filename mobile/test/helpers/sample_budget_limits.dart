import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/budget/data/budget_limit.dart';

/// The test user's limits, from docs/design/screens/Budget.dc.html, in
/// mockup order. Test data only: new accounts start with no limits.
const sampleBudgetLimits = [
  BudgetLimit(
    id: 'limit-market',
    categories: [ExpenseCategory.market],
    limitKurus: 400000,
  ),
  BudgetLimit(
    id: 'limit-yemeIcme',
    categories: [ExpenseCategory.yemeIcme],
    limitKurus: 150000,
  ),
  BudgetLimit(
    id: 'limit-eglence',
    categories: [ExpenseCategory.eglence],
    limitKurus: 60000,
  ),
  BudgetLimit(
    id: 'limit-ulasim',
    categories: [ExpenseCategory.ulasim],
    limitKurus: 80000,
  ),
];
