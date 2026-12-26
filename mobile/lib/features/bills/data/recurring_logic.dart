import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/text_utils.dart';
import 'bill.dart';
import '../../../core/l10n/l10n.dart';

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

/// Whether [r]'s day has come in the month of [today].
bool isDueThisMonth(RecurringExpense r, DateTime today) {
  final day = dateOnly(today);
  return !dueDateInMonth(r, day.year, day.month).isAfter(day);
}

/// The expenses to create for this month: one for each PERSONAL recurring
/// item whose day has arrived and that has no expense in this month yet.
/// Safe to call any number of times — it never returns a duplicate. (Shared
/// items are recorded by the database, see [hasDueSharedRecurring].)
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
      if (!r.isShared &&
          isDueThisMonth(r, day) &&
          !hasRecurringExpenseInMonth(r, existing, day))
        expenseForRecurring(r, dueDateInMonth(r, day.year, day.month)),
  ];
}

/// Whether a shared recurring item is due this month and missing from
/// [myShares] (the group expenses I have a share in). Then the app asks the
/// database to record it (record_group_recurring, 0012), which skips what is
/// already recorded and items whose payer left.
bool hasDueSharedRecurring(
  List<RecurringExpense> recurring,
  List<Expense> myShares,
  DateTime today,
) => recurring.any(
  (r) =>
      r.isShared &&
      r.payerId != null &&
      isDueThisMonth(r, today) &&
      !hasRecurringExpenseInMonth(r, myShares, today),
);

/// "Kira yarın — ₺8.000 (Test evi)": the in-app reminder for every
/// recurring item due tomorrow that I pay. A personal item is always mine;
/// a shared one only reminds its payer (and only while the payer is still a
/// current member, [isCurrentPayer]). Nothing while the "Son ödeme günü
/// hatırlat" switch is off.
List<String> recurringReminders(
  List<RecurringExpense> recurring, {
  required String? myId,
  required DateTime today,
  required bool enabled,
  required String? Function(String groupId) groupName,
  required bool Function(RecurringExpense r) isCurrentPayer,
}) {
  if (!enabled || myId == null) return const [];
  // Day + 1 (not + 24 hours, which a DST change could shift); DateTime
  // rolls over into the next month and year by itself.
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  return [
    for (final r in recurring)
      if (dueDateInMonth(r, tomorrow.year, tomorrow.month) == tomorrow &&
          (!r.isShared || (r.payerId == myId && isCurrentPayer(r))))
        recurringReminderText(r, r.isShared ? groupName(r.groupId!) : null),
  ];
}

/// "Kira yarın — ₺8.000 (Test evi)". Also the phone notification's text
/// (task 35), so the card and the notification always say the same.
String recurringReminderText(RecurringExpense r, String? groupName) {
  final text = currentL10n.recurringReminder(
    r.title,
    formatKurusCompact(r.amountKurus),
  );
  return groupName == null
      ? text
      : currentL10n.recurringReminderGroup(text, groupName);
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

/// The expense title for a paid bill, e.g. "Elektrik faturası". The same
/// text is sent to mark_bill_paid.
String paidBillTitle(Bill bill) => currentL10n.paidBillTitle(bill.type.label);

/// The expense recorded when [bill] is paid on [today]. [id] is the one the
/// database gave it (mark_bill_paid).
Expense expenseForPaidBill(Bill bill, DateTime today, {required String id}) =>
    Expense(
      id: id,
      title: paidBillTitle(bill),
      amountKurus: bill.amountKurus,
      category: ExpenseCategory.fatura,
      date: dateOnly(today),
      owner: bill.owner,
      source: ExpenseSource.manual,
      billId: bill.id,
      billType: bill.type,
    );

/// "Her ayın 1'i", "Her ayın 6'sı", "Her ayın 20'si" …
String dayOfMonthLabel(int day) =>
    currentL10n.dayOfMonthLabel(dayOfMonthNumber(day));

/// "1'i" / "1st": a day of the month on its own (the picker's items).
String dayOfMonthNumber(int day) =>
    appLanguage == AppLanguage.en ? englishOrdinal(day) : trNumberSuffix(day);

/// 1st, 2nd, 3rd, 4th … 11th, 12th, 13th, 21st …
String englishOrdinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final suffix = teen
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}
