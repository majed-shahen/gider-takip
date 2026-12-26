import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/l10n/l10n.dart';

/// The 1st of [date]'s month, at midnight.
DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

/// [month] moved by [count] months (negative = back). DateTime handles the
/// year change (month 0 = December of the year before).
DateTime addMonths(DateTime month, int count) =>
    DateTime(month.year, month.month + count);

/// Whole percent, rounded half up, with integer math only: 1 of 3 → 33,
/// 1 of 8 → 13. The same rounding as the monthly-report Edge Function
/// (report.ts), so both show the same numbers.
int roundedPercent(int part, int whole) => (part * 200 + whole) ~/ (whole * 2);

/// How a category changed against last month.
enum ChangeDirection { up, down, same, isNew }

/// One row of the Kategoriler list (and one donut segment).
class CategoryLine {
  const CategoryLine({
    required this.category,
    required this.kurus,
    required this.previousKurus,
    required this.percentOfMonth,
  });

  final ExpenseCategory category;

  /// My part this month, in kuruş.
  final int kurus;

  /// My part last month, in kuruş.
  final int previousKurus;

  /// Share of this month's total, whole percent.
  final int percentOfMonth;

  ChangeDirection get direction => changeDirection(kurus, previousKurus);

  /// Change against last month, whole percent; null when last month was 0.
  int? get changePercent => changePercentOf(kurus, previousKurus);
}

ChangeDirection changeDirection(int now, int previous) {
  if (previous == 0) {
    return now == 0 ? ChangeDirection.same : ChangeDirection.isNew;
  }
  if (now > previous) return ChangeDirection.up;
  if (now < previous) return ChangeDirection.down;
  return ChangeDirection.same;
}

int? changePercentOf(int now, int previous) =>
    previous > 0 ? roundedPercent((now - previous).abs(), previous) : null;

/// One bar of "Son 6 ay".
class MonthTotal {
  const MonthTotal(this.month, this.kurus);

  final DateTime month;
  final int kurus;
}

/// Everything Rapor shows for one month.
class MonthReport {
  const MonthReport({
    required this.month,
    required this.totalKurus,
    required this.previousTotalKurus,
    required this.categories,
    required this.lastSixMonths,
  });

  final DateTime month;
  final int totalKurus;
  final int previousTotalKurus;

  /// The categories with spending this month, largest first.
  final List<CategoryLine> categories;

  /// The 5 months before [month] and [month] itself, oldest first.
  final List<MonthTotal> lastSixMonths;

  bool get isEmpty => totalKurus == 0;

  ChangeDirection get direction =>
      changeDirection(totalKurus, previousTotalKurus);

  int? get changePercent => changePercentOf(totalKurus, previousTotalKurus);
}

/// My spending per category in [month]: personal expenses, my share of
/// group expenses, and receipts split by their items' categories
/// (Expense.categoryParts, the same rule as the monthly_category_totals
/// view in 0013 and the Budget screen).
Map<ExpenseCategory, int> categoryTotals(
  List<Expense> expenses,
  DateTime month,
) {
  final totals = <ExpenseCategory, int>{};
  for (final e in expenses) {
    if (e.date.year != month.year || e.date.month != month.month) continue;
    e.categoryParts.forEach((category, kurus) {
      totals[category] = (totals[category] ?? 0) + kurus;
    });
  }
  return totals;
}

int _sum(Map<ExpenseCategory, int> totals) =>
    totals.values.fold(0, (sum, k) => sum + k);

MonthReport buildMonthReport(List<Expense> expenses, DateTime month) {
  month = monthStart(month);
  final now = categoryTotals(expenses, month);
  final previous = categoryTotals(expenses, addMonths(month, -1));
  final total = _sum(now);

  final lines = [
    for (final MapEntry(key: category, value: kurus) in now.entries)
      if (kurus > 0)
        CategoryLine(
          category: category,
          kurus: kurus,
          previousKurus: previous[category] ?? 0,
          percentOfMonth: roundedPercent(kurus, total),
        ),
  ]..sort((a, b) => b.kurus.compareTo(a.kurus));

  return MonthReport(
    month: month,
    totalKurus: total,
    previousTotalKurus: _sum(previous),
    categories: lines,
    lastSixMonths: [
      for (var i = -5; i <= 0; i++)
        MonthTotal(
          addMonths(month, i),
          _sum(categoryTotals(expenses, addMonths(month, i))),
        ),
    ],
  );
}

/// The earliest month Rapor can go back to: the month of my oldest expense
/// (this month when there are none).
DateTime firstReportMonth(List<Expense> expenses, DateTime today) {
  var first = monthStart(today);
  for (final e in expenses) {
    final m = monthStart(e.date);
    if (m.isBefore(first)) first = m;
  }
  return first;
}

/// "↑ %12", "↓ %8", "Yeni", "Aynı".
String changeLabel(ChangeDirection direction, int? percent) =>
    switch (direction) {
      ChangeDirection.up => currentL10n.reportChangeUp('$percent'),
      ChangeDirection.down => currentL10n.reportChangeDown('$percent'),
      ChangeDirection.isNew => currentL10n.reportNew,
      ChangeDirection.same => currentL10n.reportSame,
    };
