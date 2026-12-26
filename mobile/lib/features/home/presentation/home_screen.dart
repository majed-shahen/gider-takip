import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/expense_list_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../../bills/presentation/widgets/reminder_card.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../scan/presentation/receipt_detail_screen.dart';
import '../../bank/presentation/widgets/bank_pending_banner.dart';
import '../providers/home_providers.dart';
import 'widgets/balance_card.dart';
import 'widgets/home_header.dart';
import 'widgets/quick_action_tile.dart';
import '../../../core/l10n/l10n.dart';

/// Ana Sayfa — docs/design/screens/Home.dc.html
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(homeSummaryProvider);
    final expenses = ref.watch(recentExpensesProvider);

    return Scaffold(
      // bottom: false — the bottom nav bar already handles the bottom inset.
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.sectionGap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeHeader(
                monthLabel: summary.monthLabel,
                userName: summary.userName,
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              BalanceCard(summary: summary),
              const SizedBox(height: AppSpacing.sectionGap),
              const ReminderCard(bottomGap: AppSpacing.sectionGap),
              const BankPendingBanner(bottomGap: AppSpacing.sectionGap),
              Row(
                children: [
                  Expanded(
                    child: QuickActionTile(
                      icon: Icons.document_scanner_outlined,
                      label: context.l10n.homeScanReceipt,
                      colors: CategoryColor.market,
                      onTap: () => context.push(AppRoutes.scan),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: QuickActionTile(
                      icon: Icons.bolt_outlined,
                      label: context.l10n.homeBills,
                      colors: CategoryColor.fatura,
                      onTap: () => context.push(AppRoutes.bills),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: QuickActionTile(
                      icon: Icons.group_outlined,
                      label: context.l10n.homeSharedHouse,
                      colors: CategoryColor.yemeIcme,
                      // go (not push) so it switches to the Ortak Ev tab.
                      onTap: () => context.go(AppRoutes.groups),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              SectionHeader(
                title: context.l10n.homeRecentExpenses,
                actionLabel: context.l10n.homeSeeAll,
                onAction: () => context.go(AppRoutes.history),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 14,
                  ),
                  child: AsyncStateView(
                    values: [ref.watch(expensesProvider)],
                    onRetry: () => reloadExpenses(ref),
                    builder: (_) => expenses.isEmpty
                        ? const _NoExpenses()
                        : Column(
                            children: [
                              for (final (i, e) in expenses.indexed)
                                ExpenseListTile.fromExpense(
                                  e,
                                  subtitle:
                                      '${e.category.label} · '
                                      '${ExpenseListTile.sharedTotalLabel(e) ?? e.source.label}',
                                  showDivider: i < expenses.length - 1,
                                  onTap: openExpenseAction(context, e),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A new account: no expenses yet.
class _NoExpenses extends StatelessWidget {
  const _NoExpenses();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: EmptyState(
        icon: Icons.receipt_long_outlined,
        title: context.l10n.homeNoExpensesTitle,
        message: context.l10n.homeNoExpensesMessage,
      ),
    );
  }
}
