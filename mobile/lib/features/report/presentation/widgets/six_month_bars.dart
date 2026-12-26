import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../data/month_report.dart';
import 'report_card.dart';
import '../../../../core/l10n/l10n.dart';

/// "Son 6 ay": my total per month, the selected month highlighted with its
/// amount on top. Tapping a bar opens that month.
class SixMonthBars extends StatelessWidget {
  const SixMonthBars({
    super.key,
    required this.months,
    required this.selected,
    required this.onSelect,
  });

  final List<MonthTotal> months;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  static const double _maxBarHeight = 96;
  static const double _minBarHeight = 4;

  @override
  Widget build(BuildContext context) {
    final max = months.fold(0, (m, t) => t.kurus > m ? t.kurus : m);
    return ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.reportLastSixMonths, style: AppTextStyles.bodyBold),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final t in months)
                Expanded(
                  child: _Bar(
                    total: t,
                    isSelected: t.month == selected,
                    // Display only: the bar's share of the tallest month.
                    height: max == 0
                        ? _minBarHeight
                        : (_maxBarHeight * t.kurus / max).clamp(
                            _minBarHeight,
                            _maxBarHeight,
                          ),
                    onTap: () => onSelect(t.month),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.total,
    required this.isSelected,
    required this.height,
    required this.onTap,
  });

  final MonthTotal total;
  final bool isSelected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = monthName(total.month);
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${formatMonth(total.month)} ${formatKurusCompact(total.kurus)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatKurusCompact(total.kurus),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Container(
                height: height,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                // "Kas", "Ağu": the first 3 letters.
                name.substring(0, 3),
                style: AppTextStyles.caption.copyWith(
                  color: isSelected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
