import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/l10n/l10n.dart';

/// Filter chips on the Geçmiş screen.
enum HistoryFilter {
  all,
  market,
  fatura,
  bank,
  shared;

  /// The chip text, in the app's language (task 51).
  String get label => switch (this) {
    all => currentL10n.historyFilterAll,
    market => currentL10n.categoryMarket,
    fatura => currentL10n.categoryFatura,
    bank => currentL10n.sourceBankShort,
    shared => currentL10n.historyFilterShared,
  };

  bool matches(Expense e) => switch (this) {
    all => true,
    market => e.category == ExpenseCategory.market,
    fatura => e.category == ExpenseCategory.fatura,
    bank => e.source == ExpenseSource.bank,
    shared => e.owner == ExpenseOwner.shared,
  };
}

/// Expenses that match [filter] and whose title or note contains [query]
/// (case-insensitive, Turkish-aware). Keeps the input order.
List<Expense> filterExpenses(
  List<Expense> all, {
  String query = '',
  HistoryFilter filter = HistoryFilter.all,
}) {
  final q = trLower(query.trim());

  bool matchesQuery(Expense e) =>
      q.isEmpty ||
      trLower(e.title).contains(q) ||
      (e.note != null && trLower(e.note!).contains(q));

  return all.where((e) => filter.matches(e) && matchesQuery(e)).toList();
}

class ExpenseDayGroup {
  const ExpenseDayGroup({
    required this.day,
    required this.label,
    required this.expenses,
  });

  final DateTime day;

  /// "Bugün", "Dün" or a date like "14 Kasım 2026".
  final String label;
  final List<Expense> expenses;
}

/// Groups a newest-first [list] into one group per day, keeping the order.
List<ExpenseDayGroup> groupByDay(
  List<Expense> list, {
  required DateTime today,
}) {
  final groups = <ExpenseDayGroup>[];
  for (final e in list) {
    final day = DateTime(e.date.year, e.date.month, e.date.day);
    if (groups.isEmpty || groups.last.day != day) {
      groups.add(
        ExpenseDayGroup(day: day, label: dayLabel(day, today), expenses: []),
      );
    }
    groups.last.expenses.add(e);
  }
  return groups;
}

/// "Bugün" / "Dün" / "14 Kasım 2026".
String dayLabel(DateTime day, DateTime today) {
  final todayDate = DateTime(today.year, today.month, today.day);
  // DateTime normalizes day 0 to the last day of the previous month.
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  final d = DateTime(day.year, day.month, day.day);

  if (d == todayDate) return currentL10n.dayToday;
  if (d == yesterday) return currentL10n.dayYesterday;
  return formatDate(d);
}
