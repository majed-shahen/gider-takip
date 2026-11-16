import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/text_utils.dart';

/// Round avatar showing the user's initial.
///
/// Default (Home header): 44px, light green. With [filled] (Profil card):
/// primary background and a white initial.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.onTap,
    this.size = 44,
    this.filled = false,
    this.semanticLabel,
  });

  final String name;
  final VoidCallback? onTap;
  final double size;
  final bool filled;

  /// Screen-reader label, e.g. "Profil" when tapping opens the profile.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : trUpper(name.characters.first);
    final textStyle = filled
        ? AppTextStyles.headline.copyWith(color: AppColors.surface)
        : AppTextStyles.sectionTitleSmall.copyWith(
            color: AppColors.primaryDark,
          );

    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      child: Material(
        color: filled ? AppColors.primary : AppColors.primarySoft,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Center(child: Text(initial, style: textStyle)),
          ),
        ),
      ),
    );
  }
}
