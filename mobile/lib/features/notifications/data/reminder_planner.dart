import '../../../core/utils/money_format.dart';
import '../../bills/data/bill.dart';
import '../../bills/data/recurring_logic.dart';
import '../../groups/data/group.dart';
import 'notification_ids.dart';

/// Reminders arrive at 10:00 Turkey time.
const reminderHour = 10;

/// Android keeps a limited number of alarms per app; this is far below it.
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

/// Every reminder to schedule now (task 35), soonest first:
/// - an unpaid bill: 3 days before its due day and on the day, at 10:00
///   ("Elektrik faturası 3 gün sonra — ₺300"). A group bill only while I'm
///   a current member of its group, so every current member gets it.
/// - a recurring item: the day before, at 10:00, with the same text and
///   rule as the in-app card (recurringReminders): a personal one is mine,
///   a shared one only reminds its payer while the payer is a member.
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
}) {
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
    final due = bill.dueDate;
    // Day − 3 (not − 72 hours); DateTime rolls back into the previous
    // month and year by itself (Mar 1 → Feb 26).
    add(
      'bill:${bill.id}:3d',
      DateTime(due.year, due.month, due.day - 3, reminderHour),
      billReminderTitle,
      billReminderText(bill, daysLeft: 3, groupName: groupName),
    );
    add(
      'bill:${bill.id}:0d',
      DateTime(due.year, due.month, due.day, reminderHour),
      billReminderTitle,
      billReminderText(bill, daysLeft: 0, groupName: groupName),
    );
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
      final at = DateTime(due.year, due.month, due.day - 1, reminderHour);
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

const billReminderTitle = 'Fatura hatırlatması';
const recurringReminderTitle = 'Ödeme hatırlatması';

/// "Elektrik faturası 3 gün sonra — ₺300" / "Elektrik faturası bugün son
/// gün — ₺300 (Test evi)".
String billReminderText(Bill bill, {required int daysLeft, String? groupName}) {
  final when = daysLeft == 0 ? 'bugün son gün' : '$daysLeft gün sonra';
  final text =
      '${paidBillTitle(bill)} $when — ${formatKurusCompact(bill.amountKurus)}';
  return groupName == null ? text : '$text ($groupName)';
}
