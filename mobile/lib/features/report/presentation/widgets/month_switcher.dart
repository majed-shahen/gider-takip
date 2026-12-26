import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/l10n/l10n.dart';

/// "‹ Kasım 2026 ›": the design's 40px month button, with arrows. A null
/// callback disables its arrow (no future months; nothing before the
/// oldest expense).
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSpacing.chipHeight,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.inputBorder, width: 1.5),
        borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Arrow(
            icon: Icons.chevron_left,
            tooltip: context.l10n.commonPrevMonth,
            onTap: onPrevious,
          ),
          Text(
            formatMonth(month),
            style: AppTextStyles.control.copyWith(fontWeight: FontWeight.w600),
          ),
          _Arrow(
            icon: Icons.chevron_right,
            tooltip: context.l10n.commonNextMonth,
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon),
      color: AppColors.textPrimary,
      disabledColor: AppColors.inputBorder,
      iconSize: 20,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(
        minWidth: AppSpacing.minTouch - 4,
        minHeight: AppSpacing.chipHeight - 3,
      ),
    );
  }
}
