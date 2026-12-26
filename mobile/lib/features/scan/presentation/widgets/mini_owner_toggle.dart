import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/l10n/l10n.dart';

/// The compact "Ben | Ortak | Kişi…" switch on each Tarama Sonucu row
/// (ScanResult.dc.html): the selected side is filled, dark for "Ben",
/// green for "Ortak" and dark green for "Kişi…" (task 38: chosen members,
/// shown as "Ahmet" or "2 kişi").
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
    this.peopleLabel,
    this.onPeople,
    this.ownLabel,
  });

  /// The first segment: "Ben", or the payer's name when another member
  /// paid (task 44: the item is the payer's own).
  /// Null: "Ben".
  final String? ownLabel;

  /// The item is "Ortak" or "Kişi…".
  final bool shared;

  /// "Kişi…": who the item is for ("Ahmet", "2 kişi"). Null for Ben /
  /// Ortak.
  final String? peopleLabel;

  /// Called with the new value; null when "Ortak" can't be chosen.
  final ValueChanged<bool>? onChanged;

  /// "Kişi…" tapped (opens the member picker). Used only with [onChanged].
  final VoidCallback? onPeople;
  final VoidCallback onDisabledTap;

  static const double _trackRadius = 10;
  static const double _segmentRadius = 8;
  static const double _disabledOpacity = 0.5;

  /// The "Kişi…" segment's text width: the same for "Kişi…", "Ahmet" or
  /// "Abdurrahman" (cut with …), so the toggle never changes size.
  static const double peopleLabelWidth = 56;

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
            ownLabel ?? context.l10n.receiptMe,
            selected: !shared,
            fill: AppColors.textPrimary,
            onTap: onChanged == null ? null : () => onChanged(false),
          ),
          _segment(
            context.l10n.historyFilterShared,
            selected: shared && peopleLabel == null,
            fill: AppColors.primary,
            enabled: onChanged != null,
            onTap: onChanged == null ? onDisabledTap : () => onChanged(true),
          ),
          _segment(
            peopleLabel ?? context.l10n.receiptPeoplePick,
            selected: peopleLabel != null,
            fill: AppColors.primaryDark,
            enabled: onChanged != null,
            onTap: onChanged == null ? onDisabledTap : onPeople,
            width: peopleLabelWidth,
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
    double? width,
  }) {
    final Widget text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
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
            child: width == null ? text : SizedBox(width: width, child: text),
          ),
        ),
      ),
    );
  }
}
