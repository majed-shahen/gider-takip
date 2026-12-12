import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/month_report.dart';

/// A pill with a change against last month: green when I spent less,
/// orange when more (or new), grey when the same.
class ChangeChip extends StatelessWidget {
  const ChangeChip({super.key, required this.text, required this.direction});

  final String text;
  final ChangeDirection direction;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (direction) {
      ChangeDirection.down => (AppColors.primarySoft, AppColors.primaryDark),
      ChangeDirection.up ||
      ChangeDirection.isNew => (AppColors.warningSoft, AppColors.warningText),
      ChangeDirection.same => (AppColors.segmentTrack, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
