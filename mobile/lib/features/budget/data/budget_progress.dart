import 'dart:math';

import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/text_utils.dart';
import 'budget_limit.dart';
import '../../../core/l10n/l10n.dart';

/// Warn from this share of the limit (requirements §2: "warnings at 80%").
const warningPercent = 80;

enum BudgetLevel { ok, warning, exceeded }

/// How much of one limit has been spent this month: the total of all its
/// categories (task 39).
class CategoryBudget {
  const CategoryBudget({required this.limit, required this.spentKurus});

  final BudgetLimit limit;
  final int spentKurus;

  int get limitKurus => limit.limitKurus;

  /// "Market + Yeme-İçme" or the name the user gave it.
  String get name => limit.displayName;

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
    BudgetLevel.ok => currentL10n.budgetLeft(
      formatKurusCompact(remainingKurus),
    ),
    BudgetLevel.warning => currentL10n.budgetLeftCareful(
      formatKurusCompact(remainingKurus),
    ),
    BudgetLevel.exceeded => currentL10n.budgetOver(
      formatKurusCompact(-remainingKurus),
    ),
  };
}

/// This month's progress for every limit, in the order of [limits].
List<CategoryBudget> computeBudgetProgress(
  List<BudgetLimit> limits,
  List<Expense> expenses,
  DateTime today,
) {
  // My part of each expense per category this month: a receipt by its
  // items' categories, my share of a group expense (Expense.categoryParts).
  final spent = <ExpenseCategory, int>{};
  for (final e in expenses) {
    if (e.date.year != today.year || e.date.month != today.month) continue;
    for (final MapEntry(key: c, value: kurus) in e.categoryParts.entries) {
      spent[c] = (spent[c] ?? 0) + kurus;
    }
  }

  return [
    for (final limit in limits)
      CategoryBudget(
        limit: limit,
        spentKurus: limit.categories.fold(0, (sum, c) => sum + (spent[c] ?? 0)),
      ),
  ];
}

/// Progress of the limit [c] belongs to, or null when it is in none.
CategoryBudget? budgetFor(List<CategoryBudget> progress, ExpenseCategory c) {
  for (final b in progress) {
    if (b.limit.contains(c)) return b;
  }
  return null;
}

/// The banner at the top of Bütçe limitleri.
class BudgetAlert {
  const BudgetAlert({
    required this.name,
    required this.percent,
    required this.daysLeft,
  });

  /// The limit's name, shown bold: "Market + Yeme-İçme".
  final String name;
  final int percent;

  /// Days until the end of the month (0 on the last day).
  final int daysLeft;

  /// Text after the bold limit name:
  /// " limitinin %86'sını kullandın. Ay bitimine 14 gün var."
  String get message {
    final days = daysLeft == 0
        ? currentL10n.budgetLastDay
        : currentL10n.budgetDaysLeft(daysLeft);
    // Turkish adds a case suffix to the number ("%86'sını").
    return currentL10n.budgetAlertMessage(
      percent,
      trNumberSuffix(percent, accusative: true),
      days,
    );
  }
}

/// The warning-level limit with the highest percent, or null.
/// Exceeded limits are already shown in red in their own card.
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
    name: top.name,
    percent: top.percent,
    daysLeft: daysInMonth(today.year, today.month) - today.day,
  );
}

/// SnackBar text when an expense moved its limit into warning or exceeded,
/// e.g. "Yeme-İçme limitinin %86'sı kullanıldı". Null when the category has
/// no limit, the limit stays below 80 %, or was already at that level.
String? limitCrossedMessage(CategoryBudget? before, CategoryBudget? after) {
  if (after == null || after.level == BudgetLevel.ok) return null;
  if (before != null && before.level.index >= after.level.index) return null;

  final name = after.name;
  return switch (after.level) {
    BudgetLevel.exceeded => currentL10n.budgetLimitOver(
      name,
      formatKurusCompact(-after.remainingKurus),
    ),
    _ => currentL10n.budgetLimitUsed(
      name,
      after.percent,
      trNumberSuffix(after.percent),
    ),
  };
}
