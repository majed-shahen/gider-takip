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
import '../../expenses/providers/expenses_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/bill.dart';
import '../data/due_status.dart';
import '../data/recurring_logic.dart';
import '../providers/bills_providers.dart';
import 'widgets/add_bill_sheet.dart';
import 'widgets/mark_paid_sheet.dart';

/// Faturalar — docs/design/screens/Bills.dc.html
class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  // Gap between the sections in the mockup.
  static const double _gap = 18;
  static const double _tileSize = 42;
  static const double _rowPadding = 13;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsState = ref.watch(billsProvider);
    final recurringState = ref.watch(recurringExpensesProvider);
    final expensesState = ref.watch(expensesProvider);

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
                bills: billsState.requireValue,
                recurring: recurringState.requireValue,
                expenses: expensesState.requireValue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<Bill> bills,
    required List<RecurringExpense> recurring,
    required List<Expense> expenses,
  }) {
    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SummaryCard(),
        const SizedBox(height: _gap),
        Text('Her ay otomatik', style: AppTextStyles.label),
        const SizedBox(height: _gap),
        _RowsCard(
          emptyText: 'Tekrarlanan gider yok',
          rows: [
            for (final (i, r) in recurring.indexed)
              _recurringRow(
                r,
                expenses: expenses,
                today: today,
                showDivider: i < recurring.length - 1,
              ),
          ],
        ),
        const SizedBox(height: _gap),
        Text('Faturalar', style: AppTextStyles.label),
        const SizedBox(height: _gap),
        _RowsCard(
          emptyText: 'Henüz fatura yok',
          rows: [
            for (final (i, bill) in bills.indexed)
              _billRow(
                context,
                bill,
                today: today,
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
          semanticLabel: 'Geri',
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            'Faturalar',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        AppIconButton(
          icon: Icons.add,
          semanticLabel: 'Fatura ekle',
          filled: true,
          onTap: () => showAddBillSheet(context),
        ),
      ],
    );
  }

  ExpenseListTile _recurringRow(
    RecurringExpense r, {
    required List<Expense> expenses,
    required DateTime today,
    required bool showDivider,
  }) {
    final status = hasRecurringExpenseInMonth(r, expenses, today)
        ? const DueStatus(DueStatusKind.paid, 'Ödendi')
        : dueStatus(
            dueDate: dueDateInMonth(r, today.year, today.month),
            paidAt: null,
            today: today,
          );

    return ExpenseListTile(
      leading: IconTile.icon(
        r.category.icon,
        colors: r.category.colors,
        size: _tileSize,
      ),
      title: r.title,
      subtitle: '${dayOfMonthLabel(r.dayOfMonth)} · ${_ownerLabel(r.owner)}',
      amount: formatKurusCompact(r.amountKurus),
      caption: status.label,
      captionColor: dueStatusColor(status.kind),
      verticalPadding: _rowPadding,
      showDivider: showDivider,
    );
  }

  ExpenseListTile _billRow(
    BuildContext context,
    Bill bill, {
    required DateTime today,
    required bool showDivider,
  }) {
    final status = dueStatus(
      dueDate: bill.dueDate,
      paidAt: bill.paidAt,
      today: today,
    );

    return ExpenseListTile(
      leading: IconTile.icon(
        bill.type.icon,
        colors: bill.type.colors,
        size: _tileSize,
      ),
      title: bill.type.label,
      subtitle: 'Son ödeme ${formatTrDayMonth(bill.dueDate)}',
      amount: formatKurusCompact(bill.amountKurus),
      caption: status.label,
      captionColor: dueStatusColor(status.kind),
      verticalPadding: _rowPadding,
      showDivider: showDivider,
      // Paid bills have nothing to do yet.
      onTap: bill.isPaid ? null : () => showMarkPaidSheet(context, bill),
    );
  }

  static String _ownerLabel(ExpenseOwner owner) =>
      owner == ExpenseOwner.shared ? 'Ortak' : 'Bana';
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
                    'Bu ay sabit giderler',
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
                Text('Bekleyen', style: AppTextStyles.labelRegular),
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
                'Son ödeme günü hatırlat',
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SavedSwitch(
              value: enabled,
              enabled: loaded,
              onSave: ref.read(profileProvider.notifier).setBillReminders,
            ),
          ],
        ),
      ),
    );
  }
}
