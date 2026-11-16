import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/text_utils.dart';

/// Round avatar showing the user's initial.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.onTap});

  final String name;
  final VoidCallback? onTap;

  static const double _size = 44;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : trUpper(name.characters.first);

    return Semantics(
      label: 'Profil',
      button: onTap != null,
      child: Material(
        color: AppColors.primarySoft,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: _size,
            child: Center(
              child: Text(
                initial,
                style: AppTextStyles.sectionTitleSmall.copyWith(
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
