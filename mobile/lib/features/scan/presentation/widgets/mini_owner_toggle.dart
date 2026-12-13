import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The compact "Ben | Ortak | Kişi…" switch on each Tarama Sonucu row
/// (ScanResult.dc.html): the selected side is filled, dark for "Ben",
/// green for "Ortak" and dark green for "Kişi…" (task 38: chosen members,
/// shown as "2 kişi").
///
/// "Ortak" and "Kişi…" items need a group (docs/database.md, decision 2).
/// Without [onChanged] (no group) both are dimmed and tapping them calls
/// [onDisabledTap], so the screen can explain why.
class MiniOwnerToggle extends StatelessWidget {
  const MiniOwnerToggle({
    super.key,
    required this.shared,
    required this.onChanged,
    required this.onDisabledTap,
    this.peopleCount,
    this.onPeople,
  });

  /// The item is "Ortak" or "Kişi…".
  final bool shared;

  /// "Kişi…": how many people the item is for. Null for Ben / Ortak.
  final int? peopleCount;

  /// Called with the new value; null when "Ortak" can't be chosen.
  final ValueChanged<bool>? onChanged;

  /// "Kişi…" tapped (opens the member picker). Used only with [onChanged].
  final VoidCallback? onPeople;
  final VoidCallback onDisabledTap;

  static const double _trackRadius = 10;
  static const double _segmentRadius = 8;
  static const double _disabledOpacity = 0.5;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(_trackRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(
            'Ben',
            selected: !shared,
            fill: AppColors.textPrimary,
            onTap: onChanged == null ? null : () => onChanged(false),
          ),
          _segment(
            'Ortak',
            selected: shared && peopleCount == null,
            fill: AppColors.primary,
            enabled: onChanged != null,
            onTap: onChanged == null ? onDisabledTap : () => onChanged(true),
          ),
          _segment(
            peopleCount == null ? 'Kişi…' : '$peopleCount kişi',
            selected: peopleCount != null,
            fill: AppColors.primaryDark,
            enabled: onChanged != null,
            onTap: onChanged == null ? onDisabledTap : onPeople,
          ),
        ],
      ),
    );
  }

  Widget _segment(
    String label, {
    required bool selected,
    required Color fill,
    bool enabled = true,
    VoidCallback? onTap,
  }) {
    final text = Text(
      label,
      style: AppTextStyles.small.copyWith(
        fontWeight: selected ? FontWeight.w700 : null,
        color: selected ? AppColors.surface : null,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: enabled ? 1 : _disabledOpacity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: selected
                ? BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(_segmentRadius),
                  )
                : null,
            child: text,
          ),
        ),
      ),
    );
  }
}
