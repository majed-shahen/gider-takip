import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../providers/home_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Green card with the remaining budget, a progress bar and income / expense.
class BalanceCard extends StatelessWidget {
  const BalanceCard({super.key, required this.summary});

  final HomeSummary summary;

  // White at the opacities used in the mockup.
  static final _labelColor = AppColors.surface.withValues(alpha: 0.85);
  static final _trackColor = AppColors.surface.withValues(alpha: 0.25);
  static final _boxColor = AppColors.surface.withValues(alpha: 0.14);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.heroCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.homeLeftThisMonth,
            style: AppTextStyles.labelRegular.copyWith(color: _labelColor),
          ),
          const SizedBox(height: 14),
          Text(
            formatKurus(summary.remainingKurus),
            style: AppTextStyles.amountLarge.copyWith(color: AppColors.surface),
          ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: summary.spentRatio,
            minHeight: 8,
            backgroundColor: _trackColor,
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _AmountBox(
                  label: context.l10n.homeIncome,
                  amountKurus: summary.incomeKurus,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AmountBox(
                  label: context.l10n.homeExpense,
                  amountKurus: summary.expenseKurus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmountBox extends StatelessWidget {
  const _AmountBox({required this.label, required this.amountKurus});

  final String label;
  final int amountKurus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: BalanceCard._boxColor,
        borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.small.copyWith(color: BalanceCard._labelColor),
          ),
          Text(
            formatKurus(amountKurus, showDecimals: false),
            style: AppTextStyles.sectionTitleSmall.copyWith(
              color: AppColors.surface,
            ),
          ),
        ],
      ),
    );
  }
}
