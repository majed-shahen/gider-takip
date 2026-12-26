import 'package:flutter/material.dart';

import '../../../core/models/expense.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/text_utils.dart';
import '../../bank/data/bank_transaction.dart';
import '../../bills/data/bill.dart';
import '../../bills/data/recurring_logic.dart';
import '../../budget/data/budget_progress.dart';
import '../../groups/data/group.dart';
import 'reminder_settings.dart';
import '../../../core/l10n/l10n.dart';

/// Bildirimler shows the last 30 days (task 45).
const notificationWindow = Duration(days: 30);

/// A row of my_notifications() (migration 0025): an event the database
/// knows the time of.
class ServerNotification {
  const ServerNotification({
    required this.kind,
    required this.at,
    this.groupId,
    this.otherId,
    this.label = '',
    this.amountKurus,
    this.reason,
    this.expenseId,
    this.receiptId,
    this.entryId,
  });

  factory ServerNotification.fromRow(Map<String, dynamic> row) =>
      ServerNotification(
        kind: row['kind'] as String,
        at: DateTime.parse(row['event_at'] as String).toLocal(),
        groupId: row['group_id'] as String?,
        otherId: row['other_id'] as String?,
        label: row['label'] as String? ?? '',
        amountKurus: row['amount_kurus'] as int?,
        reason: row['reason'] as String?,
        expenseId: row['expense_id'] as String?,
        receiptId: row['receipt_id'] as String?,
        entryId: row['entry_id'] as String?,
      );

  /// approval_pending, approval_approved, approval_rejected, line_paid,
  /// member_joined, member_left.
  final String kind;
  final DateTime at;
  final String? groupId;
  final String? otherId;

  /// The expense title, the ledger note, or the group name (members).
  final String label;
  final int? amountKurus;
  final String? reason;
  final String? expenseId;
  final String? receiptId;

  /// A manual Hesap defteri line.
  final String? entryId;
}

/// One row of Bildirimler. Tapping it opens [route], where the action is.
class AppNotification {
  const AppNotification({
    required this.key,
    required this.at,
    required this.icon,
    required this.text,
    required this.route,
    this.amountKurus,
    this.ofKurus,
  });

  /// Unique within the list (keys of list rows, tests).
  final String key;
  final DateTime at;
  final IconData icon;
  final String text;
  final String route;
  final int? amountKurus;

  /// A budget limit: [amountKurus] is spent of this ("₺1.120 / ₺1.400").
  final int? ofKurus;

  /// The amount on the right of the row, or null.
  String? get amountText {
    final amount = amountKurus;
    if (amount == null) return null;
    final of = ofKurus;
    return of == null
        ? formatKurusCompact(amount)
        : '${formatKurusCompact(amount)} / ${formatKurusCompact(of)}';
  }

  /// Newer than the last time Bildirimler was opened (null: never).
  bool isUnread(DateTime? seenAt) => seenAt == null || at.isAfter(seenAt);
}

/// Every notification of the last [notificationWindow], newest first:
/// [server] (approvals, ✓ paid, members) plus what the app derives itself:
/// - an unpaid bill from its first reminder moment ([settings]: daysBefore
///   before the due day, at the first time) up to the due day; overdue from
///   the day after (group bills only while I'm a current member, like the
///   reminders);
/// - a recurring item due tomorrow, from the first reminder time of the day
///   before (shared ones only for their payer, like recurringReminders);
/// - "N banka harcaması bekliyor", at the newest pending purchase;
/// - a budget limit at 80 % and at 100 %, at the expense that crossed it
///   this month.
/// A pending approval stays however old it is: it still waits for me.
List<AppNotification> buildNotifications({
  required List<ServerNotification> server,
  required List<GroupDetails> groups,
  required List<Bill> bills,
  required List<RecurringExpense> recurring,
  required List<BankTransaction> bankPending,
  required List<CategoryBudget> budgets,
  required List<Expense> expenses,
  required String? myId,
  required DateTime now,
  ReminderSettings settings = ReminderSettings.defaults,
}) {
  if (myId == null) return const [];
  final since = now.subtract(notificationWindow);
  final firstTime = settings.sorted().times.first;
  final today = DateTime(now.year, now.month, now.day);
  final list = <AppNotification>[];

  void add(AppNotification n, {bool keepOld = false}) {
    if (n.at.isAfter(now)) return;
    if (!keepOld && n.at.isBefore(since)) return;
    list.add(n);
  }

  for (final (i, s) in server.indexed) {
    final n = _fromServer(s, groups, i);
    if (n != null) add(n, keepOld: s.kind == 'approval_pending');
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
    final route = AppRoutes.billsPayPath(bill.id);
    if (today.isAfter(due)) {
      add(
        AppNotification(
          key: 'bill-late:${bill.id}',
          at: DateTime(due.year, due.month, due.day + 1),
          icon: Icons.error_outline,
          text: _withGroup(
            currentL10n.notifBillLate(paidBillTitle(bill)),
            groupName,
          ),
          amountKurus: bill.amountKurus,
          route: route,
        ),
      );
    } else {
      final first = settings.billDays(due).first;
      final daysLeft = DateTime.utc(
        due.year,
        due.month,
        due.day,
      ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
      add(
        AppNotification(
          key: 'bill-soon:${bill.id}',
          at: DateTime(
            first.year,
            first.month,
            first.day,
            firstTime ~/ 60,
            firstTime % 60,
          ),
          icon: Icons.receipt_long_outlined,
          text: _withGroup(
            daysLeft == 0
                ? currentL10n.notifBillToday(paidBillTitle(bill))
                : currentL10n.notifBillInDays(paidBillTitle(bill), daysLeft),
            groupName,
          ),
          amountKurus: bill.amountKurus,
          route: route,
        ),
      );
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
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (dueDateInMonth(r, tomorrow.year, tomorrow.month) != tomorrow) continue;
    add(
      AppNotification(
        key: 'rec:${r.id}',
        at: DateTime(
          today.year,
          today.month,
          today.day,
          firstTime ~/ 60,
          firstTime % 60,
        ),
        icon: Icons.autorenew,
        text: _withGroup(
          currentL10n.notifRecurringTomorrow(r.title),
          groupName,
        ),
        amountKurus: r.amountKurus,
        route: AppRoutes.billsRecurringPath,
      ),
    );
  }

  if (bankPending.isNotEmpty) {
    final newest = bankPending
        .map((t) => t.occurredAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    add(
      AppNotification(
        key: 'bank',
        at: newest,
        icon: Icons.sms_outlined,
        text: currentL10n.notifBankPending(bankPending.length),
        route: AppRoutes.bankAlert,
      ),
    );
  }

  for (final b in budgets) {
    for (final cross in budgetCrossings(b, expenses, now)) {
      final full = cross.percent == 100;
      add(
        AppNotification(
          key: 'budget:${b.limit.id}:${cross.percent}',
          at: cross.at,
          icon: full ? Icons.warning_amber_rounded : Icons.pie_chart_outline,
          text: full
              ? (b.spentKurus > b.limitKurus
                    ? currentL10n.notifLimitExceeded(b.name)
                    : currentL10n.notifLimitFull(b.name))
              : currentL10n.budgetLimitUsed(
                  b.name,
                  warningPercent,
                  trNumberSuffix(warningPercent),
                ),
          amountKurus: b.spentKurus,
          ofKurus: b.limitKurus,
          route: AppRoutes.budgetLimitPath(b.limit.id),
        ),
      );
    }
  }

  list.sort((a, b) => b.at.compareTo(a.at));
  return list;
}

/// When this month's spending of [b] reached 80 % and 100 % (each at most
/// once, oldest first): the time of the expense that crossed it.
List<({int percent, DateTime at})> budgetCrossings(
  CategoryBudget b,
  List<Expense> expenses,
  DateTime now,
) {
  final month = [
    for (final e in expenses)
      if (e.date.year == now.year && e.date.month == now.month) e,
  ]..sort((x, y) => x.date.compareTo(y.date));
  final result = <({int percent, DateTime at})>[];
  var spent = 0;
  for (final e in month) {
    for (final MapEntry(key: c, value: kurus) in e.categoryParts.entries) {
      if (b.limit.contains(c)) spent += kurus;
    }
    for (final p in const [warningPercent, 100]) {
      if (spent * 100 >= b.limitKurus * p &&
          !result.any((r) => r.percent == p)) {
        result.add((percent: p, at: e.date));
      }
    }
  }
  return result;
}

AppNotification? _fromServer(
  ServerNotification s,
  List<GroupDetails> groups,
  int index,
) {
  final group = groupById(groups, s.groupId);
  if (group == null) return null;
  final name =
      group.memberOf(s.otherId)?.displayName ?? currentL10n.approvalsSomeMember;
  final label = s.label.isEmpty ? currentL10n.ledgerManualLine : s.label;
  final ledger = s.otherId == null
      ? AppRoutes.groupDetailPath(group.group.id)
      : AppRoutes.ledgerPath(group.group.id, s.otherId!);
  final approvalKey = s.entryId != null
      ? 'ledger:${s.entryId}'
      : 'expense:${s.expenseId}';

  final (IconData icon, String text, String route) = switch (s.kind) {
    'approval_pending' => (
      Icons.hourglass_top_rounded,
      currentL10n.notifAwaitsApproval(name, label),
      AppRoutes.groupsApprovalPath(approvalKey),
    ),
    'approval_approved' => (
      Icons.check_circle_outline,
      currentL10n.notifApproved(name, label),
      ledger,
    ),
    'approval_rejected' => (
      Icons.cancel_outlined,
      currentL10n.notifRejected(name, label) +
          (s.reason == null || s.reason!.isEmpty ? '' : ' · ${s.reason}'),
      // A rejected group expense is resent / deleted on Ortak Ev; a
      // manual line is edited in Hesap defteri.
      s.entryId != null ? ledger : AppRoutes.groupsApprovalPath(approvalKey),
    ),
    'line_paid' => (
      Icons.done_all,
      currentL10n.notifMarkedPaid(name, label),
      ledger,
    ),
    'member_joined' => (
      Icons.person_add_alt_1_outlined,
      currentL10n.notifJoined(name, s.label),
      AppRoutes.groupDetailPath(group.group.id),
    ),
    'member_left' => (
      Icons.person_remove_outlined,
      currentL10n.notifLeft(name, s.label),
      AppRoutes.groupDetailPath(group.group.id),
    ),
    _ => (Icons.notifications_none, '', ''),
  };
  if (route.isEmpty) return null;
  return AppNotification(
    key: '${s.kind}:$index',
    at: s.at,
    icon: icon,
    text: text,
    amountKurus: s.amountKurus,
    route: route,
  );
}

String _withGroup(String text, String? groupName) => groupName == null
    ? text
    : currentL10n.recurringReminderGroup(text, groupName);

/// The sections of Bildirimler.
enum NotificationSection {
  today,
  yesterday,
  lastWeek,
  older;

  String get title => switch (this) {
    today => currentL10n.dayToday,
    yesterday => currentL10n.dayYesterday,
    lastWeek => currentL10n.notifLastWeek,
    older => currentL10n.notifOlder,
  };
}

/// By calendar days back from today, rolling (like [relativeTime]):
/// Bugün 0, Dün 1, Son 7 gün 2–6, Daha eski 7 and more.
NotificationSection sectionOf(DateTime at, DateTime now) =>
    switch (_daysAgo(at, now)) {
      <= 0 => NotificationSection.today,
      1 => NotificationSection.yesterday,
      < 7 => NotificationSection.lastWeek,
      _ => NotificationSection.older,
    };

/// Calendar days between [at]'s day and [now]'s day (UTC dates, so no
/// daylight-saving hour can skew it).
int _daysAgo(DateTime at, DateTime now) => DateTime.utc(
  now.year,
  now.month,
  now.day,
).difference(DateTime.utc(at.year, at.month, at.day)).inDays;

/// "Az önce", "5 dk önce", "3 saat önce", "Dün", "4 gün önce", "12 Kasım".
String relativeTime(DateTime at, DateTime now) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return currentL10n.notifJustNow;
  if (diff.inHours < 1) return currentL10n.notifMinutesAgo(diff.inMinutes);
  final days = _daysAgo(at, now);
  if (days == 0) return currentL10n.notifHoursAgo(diff.inHours);
  if (days == 1) return currentL10n.dayYesterday;
  if (days < 7) return currentL10n.notifDaysAgo(days);
  return formatDayMonth(at);
}
