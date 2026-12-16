import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/budget/data/budget_limit.dart';
import 'package:mobile/features/budget/data/budget_progress.dart';
import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/notifications/data/notification_center.dart';
import 'package:mobile/features/notifications/data/reminder_settings.dart';

const me = 'me';

final group = GroupDetails(
  group: const Group(id: 'g1', name: 'Ev', inviteCode: 'AAAAAA'),
  members: const [
    GroupMember(userId: me, displayName: 'Majed', isOwner: true),
    GroupMember(userId: 'ali', displayName: 'Ali', isOwner: false),
  ],
  balances: const [],
  monthPaidKurus: const {},
);

// Thursday 17 December 2026, 12:00.
final now = DateTime(2026, 12, 17, 12);

List<AppNotification> build({
  List<ServerNotification> server = const [],
  List<Bill> bills = const [],
  List<RecurringExpense> recurring = const [],
  List<CategoryBudget> budgets = const [],
  List<Expense> expenses = const [],
  DateTime? at,
}) => buildNotifications(
  server: server,
  groups: [group],
  bills: bills,
  recurring: recurring,
  bankPending: const [],
  budgets: budgets,
  expenses: expenses,
  myId: me,
  now: at ?? now,
  settings: const ReminderSettings(daysBefore: 3, everyDays: 1, times: [600]),
);

Bill bill(DateTime due) => Bill(
  id: 'b1',
  type: BillType.elektrik,
  amountKurus: 30000,
  dueDate: due,
  owner: ExpenseOwner.me,
);

Expense expense(String id, int kurus, DateTime date) => Expense(
  id: id,
  title: id,
  amountKurus: kurus,
  category: ExpenseCategory.market,
  date: date,
  owner: ExpenseOwner.me,
  source: ExpenseSource.manual,
);

void main() {
  test('a bill appears at its first reminder moment, not before', () {
    final due = DateTime(2026, 12, 19);
    final list = build(bills: [bill(due)]);
    expect(list.single.text, 'Elektrik faturası 2 gün sonra');
    // daysBefore 3 → 16 December, first time 10:00.
    expect(list.single.at, DateTime(2026, 12, 16, 10));
    expect(list.single.route, '/bills?pay=b1');

    expect(build(bills: [bill(due)], at: DateTime(2026, 12, 16, 9)), isEmpty);
  });

  test('an unpaid bill past due is late from the next day', () {
    final list = build(bills: [bill(DateTime(2026, 12, 15))]);
    expect(list.single.text, 'Elektrik faturası gecikti');
    expect(list.single.at, DateTime(2026, 12, 16));
  });

  test('rent tomorrow only reminds its payer', () {
    RecurringExpense rent(String payer) => RecurringExpense(
      id: 'r-$payer',
      title: 'Kira',
      amountKurus: 500000,
      dayOfMonth: 18,
      category: ExpenseCategory.market,
      owner: ExpenseOwner.shared,
      groupId: 'g1',
      payerId: payer,
    );
    final list = build(recurring: [rent(me), rent('ali')]);
    expect(list.single.text, 'Kira yarın (Ev)');
    expect(list.single.at, DateTime(2026, 12, 17, 10));
    expect(list.single.route, '/bills?section=recurring');
  });

  test('a budget limit notifies at the expenses that cross 80 % and 100 %', () {
    const limit = BudgetLimit(
      id: 'l1',
      categories: [ExpenseCategory.market],
      limitKurus: 10000,
    );
    final expenses = [
      expense('a', 5000, DateTime(2026, 12, 2, 9)),
      expense('b', 3000, DateTime(2026, 12, 5, 18)),
      expense('c', 4000, DateTime(2026, 12, 9, 20)),
      // Last month: not counted.
      expense('old', 9000, DateTime(2026, 11, 30)),
    ];
    final list = build(
      budgets: [const CategoryBudget(limit: limit, spentKurus: 12000)],
      expenses: expenses,
    );
    expect(
      [for (final n in list) (n.text, n.at)],
      [
        ('Market limiti aşıldı', DateTime(2026, 12, 9, 20)),
        ("Market limitinin %80'i kullanıldı", DateTime(2026, 12, 5, 18)),
      ],
    );
    expect(list.first.route, '/budget?limit=l1');
    expect(list.first.amountText, '₺120 / ₺100');
  });

  test('30 days, newest first, sections and unread against seenAt', () {
    ServerNotification row(String kind, DateTime at) => ServerNotification(
      kind: kind,
      at: at,
      groupId: 'g1',
      otherId: 'ali',
      label: kind.startsWith('member') ? 'Ev' : 'Su',
      expenseId: 'e1',
    );
    final list = build(
      server: [
        row('member_joined', DateTime(2026, 11, 1)), // older than 30 days
        row('approval_pending', DateTime(2026, 11, 1)), // still waits: kept
        row('line_paid', DateTime(2026, 12, 17, 9)),
        row('member_left', DateTime(2026, 12, 15)),
      ],
    );
    expect(
      [for (final n in list) n.text],
      [
        'Ali ödendi olarak işaretledi: Su',
        'Ali Ev grubundan ayrıldı',
        'Ali onayını bekliyor: Su',
      ],
    );
    expect(
      [for (final n in list) sectionOf(n.at, now)],
      [
        NotificationSection.today,
        NotificationSection.lastWeek,
        NotificationSection.older,
      ],
    );
    expect(list.last.route, '/groups?approval=expense%3Ae1');
    expect(list.where((n) => n.isUnread(DateTime(2026, 12, 16))).length, 1);
    expect(list.where((n) => n.isUnread(null)).length, 3);
  });

  test('sections roll by days: yesterday is "Dün" even across a Monday', () {
    final monday = DateTime(2026, 12, 14, 8);
    expect(
      sectionOf(DateTime(2026, 12, 14, 7), monday),
      NotificationSection.today,
    );
    expect(
      sectionOf(DateTime(2026, 12, 13, 23), monday),
      NotificationSection.yesterday,
    );
    expect(
      sectionOf(DateTime(2026, 12, 8, 0, 1), monday),
      NotificationSection.lastWeek,
    );
    expect(
      sectionOf(DateTime(2026, 12, 7, 23), monday),
      NotificationSection.older,
    );
  });

  test('relative times', () {
    expect(
      relativeTime(now.subtract(const Duration(seconds: 20)), now),
      'Az önce',
    );
    expect(relativeTime(DateTime(2026, 12, 17, 9), now), '3 saat önce');
    expect(relativeTime(DateTime(2026, 12, 16, 23), now), 'Dün');
    expect(relativeTime(DateTime(2026, 12, 13), now), '4 gün önce');
  });
}
