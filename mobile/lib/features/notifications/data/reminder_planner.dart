import '../../../core/utils/money_format.dart';
import '../../bills/data/bill.dart';
import '../../bills/data/recurring_logic.dart';
import '../../groups/data/group.dart';
import 'notification_ids.dart';
import 'reminder_settings.dart';
import '../../../core/l10n/l10n.dart';

/// Android keeps a limited number of alarms per app; this is far below it.
/// The nearest ones are kept; the later ones are scheduled by a later
/// re-plan (every app start and resume).
const maxReminders = 60;

/// How many upcoming months of a recurring item are scheduled. The app
/// re-plans on every start and resume, so the later ones follow.
const recurringOccurrences = 2;

/// One phone notification to schedule. [at] is a wall-clock time in Turkey
/// (the scheduler puts it in Europe/Istanbul).
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => 'PlannedReminder($at, $body)';
}

/// Every reminder to schedule now (tasks 35 and 40), soonest first:
/// - an unpaid bill: on each of [ReminderSettings.billDays] (from
///   daysBefore before the due day, every everyDays days, and the due day),
///   at each chosen time ("Elektrik faturası 3 gün sonra — ₺300"). A group
///   bill only while I'm a current member of its group; every member's
///   phone plans it with that member's own settings.
/// - a recurring item: the day before, at the first chosen time, with the
///   same text and rule as the in-app card (recurringReminders): a personal
///   one is mine, a shared one only reminds its payer while the payer is a
///   member.
///
/// Times already past [now] (Turkey time) are left out, so a bill due
/// tomorrow only gets its "bugün son gün" reminder. Nothing while the "Son
/// ödeme günü hatırlat" switch is off or nobody is signed in. A paid bill
/// has no reminders, so re-planning cancels them.
List<PlannedReminder> planReminders({
  required List<Bill> bills,
  required List<RecurringExpense> recurring,
  required List<GroupDetails> groups,
  required String? myId,
  required bool enabled,
  required DateTime now,
  ReminderSettings settings = ReminderSettings.defaults,
}) {
  final times = settings.sorted().times;
  if (!enabled || myId == null) return const [];
  final plan = <PlannedReminder>[];

  void add(String key, DateTime at, String title, String body) {
    if (at.isAfter(now)) {
      plan.add(
        PlannedReminder(
          id: notificationId(key),
          at: at,
          title: title,
          body: body,
        ),
      );
    }
  }

  for (final bill in bills) {
    if (bill.isPaid) continue;
    String? groupName;
    if (bill.isGroupBill) {
      final group = groupById(groups, bill.groupId);
      if (group == null || !group.isCurrentMember(myId)) continue;
      groupName = group.group.name;
    }
    final due = DateTime(
      bill.dueDate.year,
      bill.dueDate.month,
      bill.dueDate.day,
    );
    for (final day in settings.billDays(due)) {
      // Calendar days (UTC dates, so no daylight-saving hour can skew it).
      final daysLeft = DateTime.utc(
        due.year,
        due.month,
        due.day,
      ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
      for (final t in times) {
        add(
          'bill:${bill.id}:${_dateKey(day)}:${formatReminderTime(t)}',
          DateTime(day.year, day.month, day.day, t ~/ 60, t % 60),
          billReminderTitle,
          billReminderText(bill, daysLeft: daysLeft, groupName: groupName),
        );
      }
    }
  }

  for (final r in recurring) {
    String? groupName;
    if (r.isShared) {
      final group = groupById(groups, r.groupId);
      if (group == null ||
          r.payerId != myId ||
          !group.isCurrentMember(r.payerId)) {
        continue;
      }
      groupName = group.group.name;
    }
    var found = 0;
    // This month and the next ones, until [recurringOccurrences] reminders
    // still ahead are found.
    for (
      var i = 0;
      i <= recurringOccurrences && found < recurringOccurrences;
      i++
    ) {
      final month = DateTime(now.year, now.month + i);
      final due = dueDateInMonth(r, month.year, month.month);
      final at = DateTime(
        due.year,
        due.month,
        due.day - 1,
        times.first ~/ 60,
        times.first % 60,
      );
      if (!at.isAfter(now)) continue;
      found++;
      add(
        'rec:${r.id}:${due.year}-${due.month}',
        at,
        recurringReminderTitle,
        recurringReminderText(r, groupName),
      );
    }
  }

  plan.sort((a, b) => a.at.compareTo(b.at));
  return plan.length > maxReminders ? plan.sublist(0, maxReminders) : plan;
}

/// "2026-12-20".
String _dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

String get billReminderTitle => currentL10n.reminderBillTitle;
String get recurringReminderTitle => currentL10n.reminderRecurringTitle;

/// "Elektrik faturası 3 gün sonra — ₺300" / "Elektrik faturası bugün son
/// gün — ₺300 (Test evi)".
String billReminderText(Bill bill, {required int daysLeft, String? groupName}) {
  final title = paidBillTitle(bill);
  final amount = formatKurusCompact(bill.amountKurus);
  final text = daysLeft == 0
      ? currentL10n.reminderBillToday(title, amount)
      : currentL10n.reminderBillInDays(title, daysLeft, amount);
  return groupName == null
      ? text
      : currentL10n.recurringReminderGroup(text, groupName);
}
