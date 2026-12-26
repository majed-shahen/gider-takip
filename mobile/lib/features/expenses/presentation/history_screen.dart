import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/expense.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/category_chip.dart';
import '../../../core/widgets/expense_list_tile.dart';
import '../../scan/presentation/receipt_detail_screen.dart';
import '../data/expense_history.dart';
import '../providers/expenses_provider.dart';
import '../providers/history_providers.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/l10n/l10n.dart';

/// Geçmiş — docs/design/screens/History.dc.html
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  // Gap between the sections in the mockup.
  static const double _gap = 16;

  late final _searchController = TextEditingController(
    text: ref.read(historySearchProvider),
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(historyGroupsProvider);

    return Scaffold(
      // bottom: false — the bottom nav bar already handles the bottom inset.
      body: SafeArea(
        bottom: false,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.sectionGap,
          ),
          children: [
            _buildHeader(),
            const SizedBox(height: _gap),
            _buildSearch(),
            const SizedBox(height: _gap),
            _buildFilters(),
            AsyncStateView(
              values: [ref.watch(expensesProvider)],
              onRetry: () => reloadExpenses(ref),
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (groups.isEmpty)
                    _buildEmptyState()
                  else
                    for (final group in groups) ..._buildGroup(group),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final total = ref.watch(monthlySpentProvider);
    final labelStyle = AppTextStyles.control.copyWith(
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w400,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            context.l10n.navHistory,
            style: AppTextStyles.screenTitle,
          ),
        ),
        Text.rich(
          TextSpan(
            text: context.l10n.historyMonthLabel(
              monthName(ref.watch(currentMonthProvider)),
            ),
            style: labelStyle,
            children: [
              TextSpan(
                text: formatKurusCompact(total),
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      style: AppTextStyles.body,
      decoration: InputDecoration(
        hintText: context.l10n.historySearchHint,
        prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
      ),
      onChanged: ref.read(historySearchProvider.notifier).set,
    );
  }

  Widget _buildFilters() {
    final selected = ref.watch(historyFilterProvider);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, filter) in HistoryFilter.values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            CategoryChip(
              label: filter.label,
              selected: filter == selected,
              style: CategoryChipStyle.filter,
              onTap: () => ref.read(historyFilterProvider.notifier).set(filter),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildGroup(ExpenseDayGroup group) {
    return [
      const SizedBox(height: _gap),
      Text(group.label, style: AppTextStyles.label),
      const SizedBox(height: _gap),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            children: [
              for (final (i, e) in group.expenses.indexed)
                ExpenseListTile.fromExpense(
                  e,
                  subtitle: _subtitle(e),
                  showDivider: i < group.expenses.length - 1,
                  onTap: openExpenseAction(context, e),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  /// "Market · Fiş", "Yeme-İçme · Banka", "Fatura · Ortak · toplam ₺640"
  static String _subtitle(Expense e) {
    final sharedTotal = ExpenseListTile.sharedTotalLabel(e);
    if (sharedTotal != null) return '${e.category.label} · $sharedTotal';
    final shared = e.owner == ExpenseOwner.shared
        ? currentL10n.historySharedSuffix
        : '';
    return '${e.category.label} · ${e.source.shortLabel}$shared';
  }

  Widget _buildEmptyState() {
    final hasExpenses = ref.watch(loadedExpensesProvider).isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: EmptyState(
        icon: hasExpenses ? Icons.search_off : Icons.receipt_long_outlined,
        title: hasExpenses
            ? context.l10n.historyNoResults
            : context.l10n.homeNoExpensesTitle,
        message: hasExpenses
            ? context.l10n.historyNoResultsHint
            : context.l10n.homeNoExpensesMessage,
      ),
    );
  }
}
