import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 40×40 rounded tile showing either short text (e.g. "ŞOK") or an icon,
/// colored with a category's background / text pair.
class IconTile extends StatelessWidget {
  const IconTile.text(
    String this.text, {
    super.key,
    required this.colors,
    this.size = defaultSize,
  }) : icon = null;

  const IconTile.icon(
    IconData this.icon, {
    super.key,
    required this.colors,
    this.size = defaultSize,
  }) : text = null;

  final String? text;
  final IconData? icon;
  final CategoryColor colors;
  final double size;

  static const double defaultSize = 40;
  static const double _iconSize = 22;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
      ),
      child: icon != null
          ? Icon(icon, size: _iconSize, color: colors.text)
          : Text(
              text!,
              style: AppTextStyles.label.copyWith(
                color: colors.text,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
