import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/month_report.dart';
import 'change_chip.dart';
import 'report_card.dart';
import '../../../../core/l10n/l10n.dart';

/// "Kategoriler": each category's amount, its share of the month and the
/// change against last month.
class CategoryChangeList extends StatelessWidget {
  const CategoryChangeList({super.key, required this.lines});

  final List<CategoryLine> lines;

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.profileCategories, style: AppTextStyles.bodyBold),
          for (final (i, line) in lines.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            _CategoryRow(line: line),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.line});

  final CategoryLine line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconTile.icon(line.category.icon, colors: line.category.colors),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.category.label, style: AppTextStyles.bodyStrong),
                Text(
                  context.l10n.reportPercentThisMonth('${line.percentOfMonth}'),
                  style: AppTextStyles.small,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatKurusCompact(line.kurus),
                style: AppTextStyles.bodyBold,
              ),
              const SizedBox(height: 4),
              ChangeChip(
                text: changeLabel(line.direction, line.changePercent),
                direction: line.direction,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
