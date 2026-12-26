import 'package:flutter/material.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../data/month_report.dart';
import 'change_chip.dart';
import 'donut_chart.dart';
import 'report_card.dart';
import '../../../../core/l10n/l10n.dart';

/// A legend row / donut segment: a category, or "Diğer" for the rest.
typedef ShareSlice = ({String label, int kurus, Color color});

/// The design shows 4 categories and "Diğer"; the same here, so the donut
/// keeps a few clearly different colors.
const _maxNamedSlices = 4;

List<ShareSlice> shareSlices(List<CategoryLine> lines) {
  final named = lines
      .where((l) => l.category != ExpenseCategory.diger)
      .take(_maxNamedSlices)
      .toList();
  final rest = lines
      .where((l) => !named.contains(l))
      .fold(0, (sum, l) => sum + l.kurus);
  return [
    for (final l in named)
      (label: l.category.label, kurus: l.kurus, color: l.category.colors.chart),
    if (rest > 0)
      (
        label: ExpenseCategory.diger.label,
        kurus: rest,
        // Grey: "the rest", never confused with a category.
        color: ExpenseCategory.diger.colors.chart,
      ),
  ];
}

/// "Toplam harcama ₺13.680", the change chip, the donut and its legend.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.report});

  final MonthReport report;

  @override
  Widget build(BuildContext context) {
    final slices = shareSlices(report.categories);
    return ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.reportTotalSpent,
                      style: AppTextStyles.labelRegular,
                    ),
                    Text(
                      formatKurusCompact(report.totalKurus),
                      style: AppTextStyles.amountReport,
                    ),
                  ],
                ),
              ),
              if (report.direction != ChangeDirection.isNew)
                ChangeChip(
                  text: totalChangeText(report.direction, report.changePercent),
                  direction: report.direction,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              DonutChart(
                segments: [
                  for (final s in slices) (value: s.kurus, color: s.color),
                ],
                semanticLabel: [
                  for (final s in slices)
                    '${s.label} ${formatKurusCompact(s.kurus)}',
                ].join(', '),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    for (final (i, s) in slices.indexed) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _LegendRow(slice: s),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.slice});

  final ShareSlice slice;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.labelRegular.copyWith(
      color: AppColors.textPrimary,
    );
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: slice.color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            slice.label,
            style: style,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          formatKurusCompact(slice.kurus),
          style: style.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Geçen aya göre -%8" / "+%12" / "Geçen ayla aynı".
String totalChangeText(ChangeDirection direction, int? percent) =>
    switch (direction) {
      ChangeDirection.down => currentL10n.reportVsLastDown('$percent'),
      ChangeDirection.up => currentL10n.reportVsLastUp('$percent'),
      _ => currentL10n.reportSameAsLast,
    };
