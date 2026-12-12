import 'dart:math';

import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/text_utils.dart';
import 'budget_limit.dart';

/// Warn from this share of the limit (requirements §2: "warnings at 80%").
const warningPercent = 80;

enum BudgetLevel { ok, warning, exceeded }

/// How much of one category's monthly limit has been spent.
class CategoryBudget {
  const CategoryBudget({
    required this.category,
    required this.limitKurus,
    required this.spentKurus,
  });

  final ExpenseCategory category;
  final int limitKurus;
  final int spentKurus;

  /// Negative when the limit is exceeded.
  int get remainingKurus => limitKurus - spentKurus;

  /// Whole percent, rounded down: 1290 of 1500 → 86.
  int get percent => spentKurus * 100 ~/ limitKurus;

  /// Integer math only: no doubles for money comparisons.
  BudgetLevel get level {
    if (spentKurus > limitKurus) return BudgetLevel.exceeded;
    if (spentKurus * 100 >= limitKurus * warningPercent) {
      return BudgetLevel.warning;
    }
    return BudgetLevel.ok;
  }

  /// Filled part of the progress bar, 0.0–1.0 (display only).
  double get barFill => min(spentKurus / limitKurus, 1.0);

  /// "₺1.860 kaldı", "₺210 kaldı · dikkat", "₺120 aşıldı".
  String get caption => switch (level) {
    BudgetLevel.ok => '${formatKurusCompact(remainingKurus)} kaldı',
    BudgetLevel.warning =>
      '${formatKurusCompact(remainingKurus)} kaldı · dikkat',
    BudgetLevel.exceeded => '${formatKurusCompact(-remainingKurus)} aşıldı',
  };
}

/// This month's progress for every limit, in the order of [limits].
List<CategoryBudget> computeBudgetProgress(
  List<BudgetLimit> limits,
  List<Expense> expenses,
  DateTime today,
) {
  // My part of each expense per category: a receipt by its items'
  // categories, my share of a group expense (Expense.categoryParts).
  int spentIn(ExpenseCategory category) => expenses
      .where((e) => e.date.year == today.year && e.date.month == today.month)
      .fold(0, (sum, e) => sum + (e.categoryParts[category] ?? 0));

  return [
    for (final limit in limits)
      CategoryBudget(
        category: limit.category,
        limitKurus: limit.limitKurus,
        spentKurus: spentIn(limit.category),
      ),
  ];
}

/// Progress for one category, or null when it has no limit.
CategoryBudget? budgetFor(List<CategoryBudget> progress, ExpenseCategory c) {
  for (final b in progress) {
    if (b.category == c) return b;
  }
  return null;
}

/// The banner at the top of Bütçe limitleri.
class BudgetAlert {
  const BudgetAlert({
    required this.category,
    required this.percent,
    required this.daysLeft,
  });

  final ExpenseCategory category;
  final int percent;

  /// Days until the end of the month (0 on the last day).
  final int daysLeft;

  /// Text after the bold category name:
  /// " limitinin %86'sını kullandın. Ay bitimine 14 gün var."
  String get message {
    final days = daysLeft == 0
        ? 'Bugün ayın son günü.'
        : 'Ay bitimine $daysLeft gün var.';
    return " limitinin %${trNumberSuffix(percent, accusative: true)} "
        'kullandın. $days';
  }
}

/// The warning-level category with the highest percent, or null.
/// Exceeded categories are already shown in red in their own card.
BudgetAlert? budgetAlert(List<CategoryBudget> progress, DateTime today) {
  CategoryBudget? top;
  for (final b in progress) {
    if (b.level == BudgetLevel.warning &&
        (top == null || b.percent > top.percent)) {
      top = b;
    }
  }
  if (top == null) return null;

  return BudgetAlert(
    category: top.category,
    percent: top.percent,
    daysLeft: daysInMonth(today.year, today.month) - today.day,
  );
}

/// SnackBar text when an expense moved its category into warning or
/// exceeded, e.g. "Yeme-İçme limitinin %86'sı kullanıldı". Null when the
/// category has no limit, stays below 80 %, or was already at that level.
String? limitCrossedMessage(CategoryBudget? before, CategoryBudget? after) {
  if (after == null || after.level == BudgetLevel.ok) return null;
  if (before != null && before.level.index >= after.level.index) return null;

  final name = after.category.label;
  return switch (after.level) {
    BudgetLevel.exceeded =>
      '$name limiti ${formatKurusCompact(-after.remainingKurus)} aşıldı',
    _ => '$name limitinin %${trNumberSuffix(after.percent)} kullanıldı',
  };
}
