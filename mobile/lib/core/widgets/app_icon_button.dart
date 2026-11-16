import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// 44×44 white bordered square used for back / close buttons in screen
/// headers.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  /// Primary background with a white icon (e.g. "+" on Faturalar).
  final bool filled;

  static const double _iconSize = 20;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: semanticLabel,
      child: Material(
        color: filled ? AppColors.primary : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
          side: filled
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSpacing.minTouch,
            child: Icon(
              icon,
              size: _iconSize,
              color: filled ? AppColors.surface : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
