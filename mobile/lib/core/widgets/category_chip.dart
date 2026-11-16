import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

enum CategoryChipStyle {
  /// Form chips (Gider Ekle): 40 tall, selected = green outline.
  form,

  /// Filter chips (Geçmiş): 36 tall, selected = filled dark.
  filter,
}

/// Pill-shaped selectable chip, e.g. a category on Gider Ekle or a filter on
/// Geçmiş. Set [onTap] to null to disable it.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.style = CategoryChipStyle.form,
  }) : _dashed = false;

  /// The "+ Yeni" style: dashed border, transparent background.
  const CategoryChip.add({super.key, required this.label, required this.onTap})
    : selected = false,
      style = CategoryChipStyle.form,
      _dashed = true;

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final CategoryChipStyle style;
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
        foregroundPainter: const _DashedStadiumPainter(
          color: AppColors.inputBorder,
          strokeWidth: _borderWidth,
        ),
        child: chip,
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Opacity(opacity: onTap == null ? 0.6 : 1, child: chip),
    );
  }
}

/// Draws a dashed pill outline (Flutter has no built-in dashed border).
class _DashedStadiumPainter extends CustomPainter {
  const _DashedStadiumPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  static const double _dash = 5;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      );
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += _dash + _gap) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedStadiumPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
