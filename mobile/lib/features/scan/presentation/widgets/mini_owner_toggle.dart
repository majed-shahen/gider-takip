import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The compact "Ben | Ortak" switch on each Tarama Sonucu row.
///
/// "Ortak" items need a group (docs/database.md, decision 2), and groups
/// aren't built yet: every item is "Ben", "Ortak" is dimmed, and tapping it
/// calls [onSharedTap] (the screen explains why).
class MiniOwnerToggle extends StatelessWidget {
  const MiniOwnerToggle({super.key, required this.onSharedTap});

  final VoidCallback onSharedTap;

  static const double _trackRadius = 10;
  static const double _segmentRadius = 8;
  static const double _disabledOpacity = 0.5;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(_trackRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            selected: true,
            button: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.textPrimary,
                borderRadius: BorderRadius.circular(_segmentRadius),
              ),
              child: Text(
                'Ben',
                style: AppTextStyles.small.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.surface,
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            enabled: false,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSharedTap,
              child: Opacity(
                opacity: _disabledOpacity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text('Ortak', style: AppTextStyles.small),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
