import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

/// Square button on the dark Fiş tara page (Kapat, Flaş: 44; Galeriden
/// seç: 52). The light screens use AppIconButton instead.
class ScanIconButton extends StatelessWidget {
  const ScanIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.large = false,
  });

  final IconData icon;
  final String semanticLabel;

  /// Null shows the button dimmed and not tappable.
  final VoidCallback? onTap;

  /// The 52×52 gallery button (radius 14, icon 22).
  final bool large;

  /// Size of the large (gallery) button.
  static const double largeSize = 52;
  static const double _iconSize = 20;
  static const double _largeIconSize = 22;
  static const double _disabledOpacity = 0.4;

  @override
  Widget build(BuildContext context) {
    final size = large ? largeSize : AppSpacing.minTouch;
    return Tooltip(
      message: semanticLabel,
      child: Opacity(
        opacity: onTap == null ? _disabledOpacity : 1,
        child: Material(
          color: AppColors.scanButton,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              large ? AppSpacing.innerBoxRadius : AppSpacing.iconTileRadius,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                icon,
                size: large ? _largeIconSize : _iconSize,
                color: AppColors.surface,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
