import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_utils.dart';
import 'bill.dart';

/// The day [r] is due in [month] of [year]; day 31 falls on the last day of
/// shorter months (e.g. Feb 28).
DateTime dueDateInMonth(RecurringExpense r, int year, int month) =>
    DateTime(year, month, r.dayOfMonth.clamp(1, daysInMonth(year, month)));

/// Whether [existing] already has the expense generated from [r] in the
/// month of [date].
bool hasRecurringExpenseInMonth(
  RecurringExpense r,
  List<Expense> existing,
  DateTime date,
) => existing.any(
  (e) =>
      e.recurringId == r.id &&
      e.date.year == date.year &&
      e.date.month == date.month,
);

/// The expenses to create for this month: one for each recurring item whose
/// day has arrived and that has no expense in this month yet. Safe to call
/// any number of times — it never returns a duplicate.
///
/// Only the month of [today] is checked; months the app was not opened in
/// are not filled in afterwards.
List<Expense> missingRecurringExpenses(
  List<RecurringExpense> recurring,
  List<Expense> existing,
  DateTime today,
) {
  final day = dateOnly(today);
  return [
    for (final r in recurring)
      if (!dueDateInMonth(r, day.year, day.month).isAfter(day) &&
          !hasRecurringExpenseInMonth(r, existing, day))
        expenseForRecurring(r, dueDateInMonth(r, day.year, day.month)),
  ];
}

Expense expenseForRecurring(RecurringExpense r, DateTime date) => Expense(
  // One id per item and month, so the same month can never be added twice.
  id: 'recurring-${r.id}-${date.year}-${date.month}',
  title: r.title,
  amountKurus: r.amountKurus,
  category: r.category,
  date: dateOnly(date),
  owner: r.owner,
  source: ExpenseSource.manual,
  recurringId: r.id,
);

/// The expense recorded when [bill] is paid on [today].
Expense expenseForPaidBill(Bill bill, DateTime today) => Expense(
  id: 'bill-paid-${bill.id}',
  title: '${bill.type.label} faturası',
  amountKurus: bill.amountKurus,
  category: ExpenseCategory.fatura,
  date: dateOnly(today),
  owner: bill.owner,
  source: ExpenseSource.manual,
  badge: bill.type.badge,
  billId: bill.id,
);

/// "Her ayın 1'i", "Her ayın 6'sı", "Her ayın 20'si" …
String dayOfMonthLabel(int day) => "Her ayın ${dayWithSuffix(day)}";

/// "1'i", "2'si", "3'ü", "6'sı", "9'u", "10'u", "20'si", "30'u" …
///
/// Turkish picks the suffix from the last spoken number word:
/// bir/beş/sekiz → 'i, iki/yedi/yirmi → 'si, üç/dört → 'ü, altı → 'sı,
/// dokuz/on/otuz → 'u.
String dayWithSuffix(int day) {
  const onesSuffix = {
    1: "'i",
    2: "'si",
    3: "'ü",
    4: "'ü",
    5: "'i",
    6: "'sı",
    7: "'si",
    8: "'i",
    9: "'u",
  };
  const tensSuffix = {1: "'u", 2: "'si", 3: "'u"};

  final ones = day % 10;
  final suffix = ones == 0 ? tensSuffix[day ~/ 10]! : onesSuffix[ones]!;
  return '$day$suffix';
}
