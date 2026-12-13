import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'dashed_border.dart';

enum CategoryChipStyle {
  /// Form chips (Gider Ekle): 40 tall, selected = green outline.
  form,

  /// Filter chips (Geçmiş): 36 tall, selected = filled dark.
  filter,
}

/// Pill-shaped selectable chip, e.g. a category on Gider Ekle or a filter on
/// Geçmiş. Set [onTap] to null to disable it; [dimmed] only looks
/// disabled but stays tappable (e.g. to explain why it can't be chosen).
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.style = CategoryChipStyle.form,
    this.dimmed = false,
  }) : _dashed = false;

  /// The "+ Yeni" style: dashed border, transparent background.
  const CategoryChip.add({super.key, required this.label, required this.onTap})
    : selected = false,
      style = CategoryChipStyle.form,
      dimmed = false,
      _dashed = true;

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final CategoryChipStyle style;
  final bool dimmed;
  final bool _dashed;

  static const double _borderWidth = 1.5;
  static const double _selectedBorderWidth = 2;
  static const _unselectedSide = BorderSide(
    color: AppColors.inputBorder,
    width: _borderWidth,
  );

  @override
  Widget build(BuildContext context) {
    final isFilter = style == CategoryChipStyle.filter;

    final Color background;
    final Color textColor;
    final BorderSide side;
    if (selected && isFilter) {
      background = AppColors.textPrimary;
      textColor = AppColors.surface;
      side = BorderSide.none;
    } else if (selected) {
      background = AppColors.primarySoft;
      textColor = AppColors.primaryDark;
      side = const BorderSide(
        color: AppColors.primary,
        width: _selectedBorderWidth,
      );
    } else if (_dashed) {
      background = Colors.transparent;
      textColor = AppColors.textSecondary;
      side = BorderSide.none;
    } else {
      background = AppColors.surface;
      textColor = AppColors.textPrimary;
      side = _unselectedSide;
    }

    Widget chip = Material(
      color: background,
      shape: StadiumBorder(side: side),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: isFilter
              ? AppSpacing.filterChipHeight
              : AppSpacing.chipHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isFilter ? 14 : 16),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style:
                    (isFilter
                            ? AppTextStyles.labelRegular
                            : AppTextStyles.control)
                        .copyWith(
                          color: textColor,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
              ),
            ),
          ),
        ),
      ),
    );

    if (_dashed) {
      chip = CustomPaint(
        foregroundPainter: const DashedBorderPainter(
          color: AppColors.inputBorder,
          strokeWidth: _borderWidth,
        ),
        child: chip,
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null && !dimmed,
      child: Opacity(opacity: onTap == null || dimmed ? 0.6 : 1, child: chip),
    );
  }
}
