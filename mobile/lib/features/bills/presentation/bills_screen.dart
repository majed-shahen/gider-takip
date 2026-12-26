import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/expense.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/expense_list_tile.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/saved_switch.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/data/approval.dart';
import '../../groups/data/group.dart';
import '../../groups/presentation/widgets/payer_picker.dart';
import '../../groups/providers/groups_providers.dart';
import '../../notifications/presentation/notification_permission_flow.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/bill.dart';
import '../data/due_status.dart';
import '../data/recurring_logic.dart';
import '../providers/bills_providers.dart';
import 'widgets/add_bill_sheet.dart';
import 'widgets/mark_paid_sheet.dart';
import 'widgets/recurring_detail_sheet.dart';
import 'widgets/reminder_card.dart';
import 'widgets/undo_bill_payment.dart';
import '../../../core/widgets/scroll_into_view.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/l10n/l10n.dart';

/// Faturalar — docs/design/screens/Bills.dc.html
class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key, this.payBillId, this.showRecurring = false});

  /// Opens the pay sheet of this bill once it's loaded (Bildirimler, task
  /// 45). Nothing if it's paid meanwhile.
  final String? payBillId;

  /// Scrolls to "Her ay otomatik" (Bildirimler: rent tomorrow).
  final bool showRecurring;

  // Gap between the sections in the mockup.
  static const double _gap = 18;
  static const double _tileSize = 42;
  static const double _rowPadding = 13;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsState = ref.watch(billsProvider);
    final recurringState = ref.watch(recurringExpensesProvider);
    final expensesState = ref.watch(expensesProvider);
    // For the group bills' names; the list doesn't wait for them.
    final groups = ref.watch(myGroupsProvider).value ?? const [];
    final me = ref.watch(authProvider)?.id;
    final today = ref.watch(todayProvider);
    // Group bills I paid that still wait or were rejected (task 50).
    final undoable = undoableBillIds(
      ref.watch(approvalsProvider).value ?? const [],
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingBottom,
          ),
          children: [
            _buildHeader(context),
            const SizedBox(height: _gap),
            AsyncStateView(
              values: [billsState, recurringState, expensesState],
              onRetry: () => reloadExpenses(ref),
              builder: (context) => _buildContent(
                context,
                ref,
                undoable: undoable,
                bills: billsState.requireValue,
                recurring: recurringState.requireValue,
                expenses: expensesState.requireValue,
                groups: groups,
                me: me,
                today: today,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref, {
    required Set<String> undoable,
    required List<Bill> bills,
    required List<RecurringExpense> recurring,
    required List<Expense> expenses,
    required List<GroupDetails> groups,
    required String? me,
    required DateTime today,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (payBillId != null)
          _OpenPaySheetOnce(bill: _unpaid(bills, payBillId!), groups: groups),
        const ReminderCard(bottomGap: _gap),
        const _SummaryCard(),
        const SizedBox(height: _gap),
        ScrollIntoView(
          active: showRecurring,
          child: Text(
            context.l10n.profileRecurringExpenses,
            style: AppTextStyles.label,
          ),
        ),
        const SizedBox(height: _gap),
        _RowsCard(
          emptyText: context.l10n.billsNoRecurring,
          rows: [
            for (final (i, r) in recurring.indexed)
              _recurringRow(
                context,
                r,
                expenses: expenses,
                today: today,
                groups: groups,
                me: me,
                showDivider: i < recurring.length - 1,
              ),
          ],
        ),
        const SizedBox(height: _gap),
        Text(context.l10n.homeBills, style: AppTextStyles.label),
        const SizedBox(height: _gap),
        _RowsCard(
          emptyText: context.l10n.billsNone,
          rows: [
            for (final (i, bill) in bills.indexed)
              _billRow(
                context,
                ref,
                bill,
                undoable: undoable.contains(bill.id),
                today: today,
                groups: groups,
                me: me,
                showDivider: i < bills.length - 1,
              ),
          ],
        ),
        const SizedBox(height: _gap),
        const _ReminderToggle(),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: context.l10n.commonBack,
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            context.l10n.homeBills,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        AppIconButton(
          icon: Icons.add,
          semanticLabel: context.l10n.billsAdd,
          filled: true,
          onTap: () => showAddBillSheet(context),
        ),
      ],
    );
  }

  ExpenseListTile _recurringRow(
    BuildContext context,
    RecurringExpense r, {
    required List<Expense> expenses,
    required DateTime today,
    required List<GroupDetails> groups,
    required String? me,
    required bool showDivider,
  }) {
    final status = hasRecurringExpenseInMonth(r, expenses, today)
        ? DueStatus(DueStatusKind.paid, context.l10n.ledgerPaid)
        : dueStatus(
            dueDate: dueDateInMonth(r, today.year, today.month),
            paidAt: null,
            today: today,
          );
    final day = dayOfMonthLabel(r.dayOfMonth);
    final group = groupById(groups, r.groupId);
    // A shared item: "Ortak · Test evi · Ahmet öder". When the payer left it
    // isn't recorded, so that replaces the status.
    final payer = group == null ? null : payerLabel(group, r.payerId, me);
    final payerLeft = group != null && payer == null;

    return ExpenseListTile(
      leading: IconTile.icon(
        r.category.icon,
        colors: r.category.colors,
        size: _tileSize,
      ),
      title: r.title,
      subtitle: !r.isShared
          ? context.l10n.billsRecurringOwnerLine(day, _ownerLabel(r.owner))
          : [
              day,
              context.l10n.historyFilterShared,
              group?.group.name ?? context.l10n.commonGroup,
              ?payer,
            ].join(' · '),
      amount: formatKurusCompact(r.amountKurus),
      caption: payerLeft ? payerLeftLabel : status.label,
      captionColor: payerLeft
          ? AppColors.warningText
          : dueStatusColor(status.kind),
      verticalPadding: _rowPadding,
      showDivider: showDivider,
      // A shared item: the owner edits it, members see the details.
      onTap: r.isShared && group != null
          ? () => showRecurringDetailSheet(context, r, group: group)
          : null,
    );
  }

  ExpenseListTile _billRow(
    BuildContext context,
    WidgetRef ref,
    Bill bill, {
    required bool undoable,
    required DateTime today,
    required List<GroupDetails> groups,
    required String? me,
    required bool showDivider,
  }) {
    final status = dueStatus(
      dueDate: bill.dueDate,
      paidAt: bill.paidAt,
      today: today,
    );
    final group = groupById(groups, bill.groupId);
    final period = bill.periodMonth;
    // A scanned bill also shows its month: "Kasım 2026 · Son ödeme 28 Kas".
    final due = [
      if (period != null) formatMonth(period),
      context.l10n.billsDue(formatDayMonth(bill.dueDate)),
    ].join(' · ');
    final company = bill.company;
    // A group bill another member paid: "Ahmet ödedi".
    final payer = bill.isPaid && bill.paidBy != me
        ? group?.memberOf(bill.paidBy)?.displayName
        : null;

    return ExpenseListTile(
      leading: IconTile.icon(
        bill.type.icon,
        colors: bill.type.colors,
        size: _tileSize,
      ),
      // "Elektrik · CK Enerji" for a scanned bill.
      title: company == null
          ? bill.type.label
          : context.l10n.billsTitleCompany(bill.type.label, company),
      subtitle: bill.isGroupBill
          ? context.l10n.billsGroupLine(
              due,
              group?.group.name ?? context.l10n.commonGroup,
            )
          : due,
      amount: formatKurusCompact(bill.amountKurus),
      caption: payer == null
          ? status.label
          : context.l10n.ledgerOtherPaid(payer),
      captionColor: dueStatusColor(status.kind),
      verticalPadding: _rowPadding,
      showDivider: showDivider,
      // A paid bill can only be undone while the others haven't all
      // approved it (task 50); after that, nothing to do.
      onTap: !bill.isPaid
          ? () => showMarkPaidSheet(context, bill, group: group)
          : undoable
          ? () => confirmUndoBillPayment(context, ref, bill.id)
          : null,
    );
  }

  static String _ownerLabel(ExpenseOwner owner) => owner == ExpenseOwner.shared
      ? currentL10n.historyFilterShared
      : currentL10n.billsForMe;

  static Bill? _unpaid(List<Bill> bills, String id) {
    for (final b in bills) {
      if (b.id == id && !b.isPaid) return b;
    }
    return null;
  }
}

/// Opens the pay sheet of [bill] once, after the first frame.
class _OpenPaySheetOnce extends StatefulWidget {
  const _OpenPaySheetOnce({required this.bill, required this.groups});

  final Bill? bill;
  final List<GroupDetails> groups;

  @override
  State<_OpenPaySheetOnce> createState() => _OpenPaySheetOnceState();
}

class _OpenPaySheetOnceState extends State<_OpenPaySheetOnce> {
  @override
  void initState() {
    super.initState();
    final bill = widget.bill;
    if (bill == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showMarkPaidSheet(
        context,
        bill,
        group: groupById(widget.groups, bill.groupId),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Status text color: green when paid, orange when upcoming, red when late.
Color dueStatusColor(DueStatusKind kind) => switch (kind) {
  DueStatusKind.paid => AppColors.primaryDark,
  DueStatusKind.upcoming => AppColors.warningText,
  DueStatusKind.overdue => AppColors.danger,
};

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(billsSummaryProvider);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.billsFixedThisMonth,
                    style: AppTextStyles.labelRegular,
                  ),
                  Text(
                    formatKurusCompact(summary.fixedTotalKurus),
                    style: AppTextStyles.amountMedium,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  context.l10n.billsPending,
                  style: AppTextStyles.labelRegular,
                ),
                Text(
                  formatKurusCompact(summary.pendingKurus),
                  style: AppTextStyles.amountSmall.copyWith(
                    color: AppColors.warningText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// White card holding a list of rows.
class _RowsCard extends StatelessWidget {
  const _RowsCard({required this.rows, required this.emptyText});

  final List<Widget> rows;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: rows.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(emptyText, style: AppTextStyles.small),
              )
            : Column(children: rows),
      ),
    );
  }
}

class _ReminderToggle extends ConsumerWidget {
  const _ReminderToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(billRemindersProvider);
    final loaded = ref.watch(profileProvider).hasValue;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.profileBillReminders,
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SavedSwitch(
              value: enabled,
              enabled: loaded,
              onSave: (on) => setBillReminders(context, ref, on),
            ),
          ],
        ),
      ),
    );
  }
}
