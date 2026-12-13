import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/notifications/data/local_notifications.dart';
import 'package:mobile/features/notifications/data/notification_ids.dart';
import 'package:mobile/features/notifications/data/reminder_planner.dart';
import 'package:mobile/features/notifications/data/reminder_settings.dart';

const me = 'user-me';
const ayse = 'user-ayse';
const former = 'user-former';

Bill bill(
  String id,
  DateTime due, {
  int kurus = 30000,
  BillType type = BillType.elektrik,
  String? groupId,
  DateTime? paidAt,
}) => Bill(
  id: id,
  type: type,
  amountKurus: kurus,
  dueDate: due,
  owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
  groupId: groupId,
  paidAt: paidAt,
);

RecurringExpense rent({
  int day = 1,
  String? groupId,
  String? payerId,
  String id = 'rent',
}) => RecurringExpense(
  id: id,
  title: 'Kira',
  amountKurus: 800000,
  dayOfMonth: day,
  category: ExpenseCategory.kira,
  owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
  groupId: groupId,
  payerId: payerId,
);

/// "Test evi": me and Ayşe current, [former] left.
final house = GroupDetails(
  group: const Group(id: 'g1', name: 'Test evi', inviteCode: 'K7M2QX'),
  members: [
    const GroupMember(userId: me, displayName: 'Majed', isOwner: true),
    const GroupMember(userId: ayse, displayName: 'Ayşe', isOwner: false),
    GroupMember(
      userId: former,
      displayName: 'Eski',
      isOwner: false,
      leftAt: DateTime(2026, 11, 1),
    ),
  ],
  balances: const [],
  monthPaidKurus: const {},
);

List<PlannedReminder> plan({
  List<Bill> bills = const [],
  List<RecurringExpense> recurring = const [],
  String? myId = me,
  bool enabled = true,
  required DateTime now,
  ReminderSettings settings = ReminderSettings.defaults,
}) => planReminders(
  bills: bills,
  recurring: recurring,
  groups: [house],
  myId: myId,
  enabled: enabled,
  now: now,
  settings: settings,
);

void main() {
  group('bills', () {
    test('3 days before and on the due day, both at 10:00', () {
      final result = plan(
        bills: [bill('b1', DateTime(2026, 12, 20))],
        now: DateTime(2026, 12, 12, 9),
      );
      expect(
        [for (final r in result) r.at],
        [DateTime(2026, 12, 17, 10), DateTime(2026, 12, 20, 10)],
      );
      expect(
        [for (final r in result) r.body],
        [
          'Elektrik faturası 3 gün sonra — ₺300',
          'Elektrik faturası bugün son gün — ₺300',
        ],
      );
      expect(result.first.title, billReminderTitle);
    });

    test('times already past are left out', () {
      final due = DateTime(2026, 12, 13);
      // Due tomorrow: only "bugün son gün".
      expect(
        plan(
          bills: [bill('b1', due)],
          now: DateTime(2026, 12, 12, 9),
        ).map((r) => r.at),
        [DateTime(2026, 12, 13, 10)],
      );
      // The due day after 10:00: nothing.
      expect(
        plan(bills: [bill('b1', due)], now: DateTime(2026, 12, 13, 10, 1)),
        isEmpty,
      );
      // Overdue: nothing.
      expect(
        plan(bills: [bill('b1', due)], now: DateTime(2026, 12, 20)),
        isEmpty,
      );
    });

    test('3 days before rolls back over the month and year end', () {
      // 2027 is not a leap year: Mar 1 − 3 days = Feb 26.
      expect(
        plan(
          bills: [bill('b1', DateTime(2027, 3, 1))],
          now: DateTime(2027, 2, 1),
        ).first.at,
        DateTime(2027, 2, 26, 10),
      );
      expect(
        plan(
          bills: [bill('b1', DateTime(2027, 1, 2))],
          now: DateTime(2026, 12, 12),
        ).first.at,
        DateTime(2026, 12, 30, 10),
      );
    });

    test('a paid bill has no reminders', () {
      expect(
        plan(
          bills: [
            bill('b1', DateTime(2026, 12, 20), paidAt: DateTime(2026, 12, 12)),
          ],
          now: DateTime(2026, 12, 12),
        ),
        isEmpty,
      );
    });

    test('kuruş are shown when there are any', () {
      expect(
        plan(
          bills: [bill('b1', DateTime(2026, 12, 20), kurus: 18340)],
          now: DateTime(2026, 12, 12),
        ).first.body,
        'Elektrik faturası 3 gün sonra — ₺183,40',
      );
    });
  });

  group('group bills', () {
    final shared = bill(
      'g-bill',
      DateTime(2026, 12, 20),
      type: BillType.su,
      groupId: 'g1',
    );

    test('every current member gets them, with the house name', () {
      for (final member in [me, ayse]) {
        final result = plan(
          bills: [shared],
          myId: member,
          now: DateTime(2026, 12, 12),
        );
        expect(result, hasLength(2), reason: member);
        expect(result.first.body, 'Su faturası 3 gün sonra — ₺300 (Test evi)');
      }
    });

    test('a member who left gets none', () {
      expect(
        plan(bills: [shared], myId: former, now: DateTime(2026, 12, 12)),
        isEmpty,
      );
    });

    test('none while the group is unknown (not loaded)', () {
      expect(
        planReminders(
          bills: [shared],
          recurring: const [],
          groups: const [],
          myId: me,
          enabled: true,
          now: DateTime(2026, 12, 12),
        ),
        isEmpty,
      );
    });
  });

  group('recurring items', () {
    test('a personal one: the day before at 10:00, next 2 months', () {
      final result = plan(
        recurring: [rent(day: 15)],
        now: DateTime(2026, 12, 12),
      );
      expect(
        [for (final r in result) r.at],
        [DateTime(2026, 12, 14, 10), DateTime(2027, 1, 14, 10)],
      );
      expect(result.first.body, 'Kira yarın — ₺8.000');
      expect(result.first.title, recurringReminderTitle);
    });

    test('this month passed: the next two months', () {
      expect(
        plan(
          recurring: [rent(day: 5)],
          now: DateTime(2026, 12, 12),
        ).map((r) => r.at),
        [DateTime(2027, 1, 4, 10), DateTime(2027, 2, 4, 10)],
      );
    });

    test('day 31 falls on Feb 28, so the reminder is Feb 27', () {
      expect(
        plan(recurring: [rent(day: 31)], now: DateTime(2027, 2, 1)).first.at,
        DateTime(2027, 2, 27, 10),
      );
    });

    test('due on the 1st: the last day of the previous month', () {
      expect(
        plan(recurring: [rent(day: 1)], now: DateTime(2026, 12, 12)).first.at,
        DateTime(2026, 12, 31, 10),
      );
    });

    test('a shared one only reminds its payer', () {
      final shared = rent(day: 15, groupId: 'g1', payerId: ayse);
      expect(
        plan(recurring: [shared], myId: me, now: DateTime(2026, 12, 12)),
        isEmpty,
      );
      final payer = plan(
        recurring: [shared],
        myId: ayse,
        now: DateTime(2026, 12, 12),
      );
      expect(payer, hasLength(2));
      expect(payer.first.body, 'Kira yarın — ₺8.000 (Test evi)');
    });

    test('a payer who left the house gets none', () {
      expect(
        plan(
          recurring: [rent(day: 15, groupId: 'g1', payerId: former)],
          myId: former,
          now: DateTime(2026, 12, 12),
        ),
        isEmpty,
      );
    });
  });

  group('reminder settings (task 40)', () {
    test('every 2 days from 10 before, at 09:00 and 20:00', () {
      final result = plan(
        bills: [bill('b1', DateTime(2026, 12, 20))],
        now: DateTime(2026, 12, 1),
        settings: const ReminderSettings(
          daysBefore: 10,
          everyDays: 2,
          times: [1200, 540],
        ),
      );
      expect(result, hasLength(12));
      expect(
        [for (final r in result.take(3)) r.at],
        [
          DateTime(2026, 12, 10, 9),
          DateTime(2026, 12, 10, 20),
          DateTime(2026, 12, 12, 9),
        ],
      );
      expect(result.first.body, 'Elektrik faturası 10 gün sonra — ₺300');
      expect(result.last.at, DateTime(2026, 12, 20, 20));
      expect(result.last.body, 'Elektrik faturası bugün son gün — ₺300');
    });

    test('rolls back over the month end, the due day always included', () {
      // 2027: Feb has 28 days. 5 before Mar 1 = Feb 24, then every 2.
      expect(
        plan(
          bills: [bill('b1', DateTime(2027, 3, 1))],
          now: DateTime(2027, 2, 1),
          settings: const ReminderSettings(
            daysBefore: 5,
            everyDays: 2,
            times: [600],
          ),
        ).map((r) => r.at),
        [
          DateTime(2027, 2, 24, 10),
          DateTime(2027, 2, 26, 10),
          DateTime(2027, 2, 28, 10),
          DateTime(2027, 3, 1, 10),
        ],
      );
    });

    test('a time already past today is skipped, the later one kept', () {
      expect(
        plan(
          bills: [bill('b1', DateTime(2026, 12, 13))],
          now: DateTime(2026, 12, 12, 12),
          settings: const ReminderSettings(
            daysBefore: 1,
            everyDays: 1,
            times: [540, 1200],
          ),
        ).map((r) => r.at),
        [
          DateTime(2026, 12, 12, 20),
          DateTime(2026, 12, 13, 9),
          DateTime(2026, 12, 13, 20),
        ],
      );
    });

    test('a recurring item: the day before, at the earliest time', () {
      expect(
        plan(
          recurring: [rent(day: 15)],
          now: DateTime(2026, 12, 12),
          settings: const ReminderSettings(
            daysBefore: 3,
            everyDays: 3,
            times: [1200, 545],
          ),
        ).first.at,
        DateTime(2026, 12, 14, 9, 5),
      );
    });
  });

  test('switch off or signed out: nothing', () {
    final bills = [bill('b1', DateTime(2026, 12, 20))];
    final now = DateTime(2026, 12, 12);
    expect(plan(bills: bills, enabled: false, now: now), isEmpty);
    expect(plan(bills: bills, myId: null, now: now), isEmpty);
  });

  test('soonest first and at most $maxReminders', () {
    final result = plan(
      bills: [
        for (var i = 0; i < 40; i++)
          bill('b$i', DateTime(2026, 12, 20).add(Duration(days: 39 - i))),
      ],
      now: DateTime(2026, 12, 12),
    );
    expect(result, hasLength(maxReminders));
    for (var i = 1; i < result.length; i++) {
      expect(result[i].at.isBefore(result[i - 1].at), isFalse);
    }
  });

  test('ids are stable and different per reminder', () {
    final bills = [
      bill('b1', DateTime(2026, 12, 20)),
      bill('b2', DateTime(2026, 12, 20)),
    ];
    final now = DateTime(2026, 12, 12);
    final first = plan(bills: bills, recurring: [rent(day: 15)], now: now);
    final again = plan(bills: bills, recurring: [rent(day: 15)], now: now);
    expect([for (final r in again) r.id], [for (final r in first) r.id]);
    expect({for (final r in first) r.id}, hasLength(first.length));
    expect(notificationId('bill:b1:3d'), notificationId('bill:b1:3d'));
    expect(notificationId('bill:b1:3d'), isNonNegative);
  });

  test('a tapped notification opens the right screen', () {
    expect(routeForPayload(remindersPayload), '/bills');
    expect(routeForPayload(bankPayload), '/bank-alert');
    expect(routeForPayload(null), isNull);
    expect(routeForPayload('other'), isNull);
  });

  test('Turkey time is UTC+3', () {
    final now = turkeyNow();
    final utc = DateTime.now().toUtc();
    final shifted = DateTime(
      utc.year,
      utc.month,
      utc.day,
      utc.hour + 3,
      utc.minute,
    );
    expect(now.difference(shifted).inMinutes.abs(), lessThanOrEqualTo(1));
  });
}
