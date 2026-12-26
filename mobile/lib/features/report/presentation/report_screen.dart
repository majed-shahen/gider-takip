import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../providers/report_providers.dart';
import 'widgets/ai_insights_section.dart';
import 'widgets/category_change_list.dart';
import 'widgets/month_switcher.dart';
import 'widgets/six_month_bars.dart';
import 'widgets/summary_card.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/l10n/l10n.dart';

/// Rapor — docs/design/screens/Report.dc.html, plus the donut, "Son 6 ay"
/// and the category list (task 33). One month at a time; only my part of
/// shared expenses counts, and receipts count per item category.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  // Gap between the sections in the mockup.
  static const double _gap = 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(reportMonthProvider);
    final first = ref.watch(firstReportMonthProvider);
    final notifier = ref.read(reportMonthProvider.notifier);
    final thisMonth = ref.watch(currentMonthProvider);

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.navReport,
                    style: AppTextStyles.screenTitle,
                  ),
                ),
                MonthSwitcher(
                  month: month,
                  onPrevious: month.isAfter(first) ? notifier.previous : null,
                  onNext: month.isBefore(thisMonth) ? notifier.next : null,
                ),
              ],
            ),
            const SizedBox(height: _gap),
            AsyncStateView(
              values: [ref.watch(expensesProvider)],
              onRetry: () => reloadExpenses(ref),
              builder: (context) => _ReportContent(month: month),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportContent extends ConsumerWidget {
  const _ReportContent({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(monthReportProvider);
    const gap = ReportScreen._gap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: EmptyState(
              icon: Icons.bar_chart_outlined,
              title: context.l10n.reportEmptyTitle,
              message: context.l10n.reportEmptyMessage,
            ),
          )
        else ...[
          SummaryCard(report: report),
          const SizedBox(height: gap),
          SixMonthBars(
            months: report.lastSixMonths,
            selected: report.month,
            onSelect: ref.read(reportMonthProvider.notifier).select,
          ),
          const SizedBox(height: gap),
          CategoryChangeList(lines: report.categories),
        ],
        const SizedBox(height: gap),
        AiInsightsSection(
          // A new month starts without the last month's message.
          key: ValueKey(month),
          month: month,
          canGenerate: !report.isEmpty,
        ),
      ],
    );
  }
}
