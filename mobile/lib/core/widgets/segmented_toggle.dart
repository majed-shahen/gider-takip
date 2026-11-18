import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Two side-by-side options where exactly one is selected,
/// e.g. "Sadece bana" / "Ortak ev".
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.disabled = const {},
  }) : assert(options.length == 2, 'SegmentedToggle takes two options');

  final List<(T value, String label)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Options shown greyed out that can't be chosen (e.g. "Ortak ev" until
  /// groups exist).
  final Set<T> disabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _option(options[0])),
        const SizedBox(width: 10),
        Expanded(child: _option(options[1])),
      ],
    );
  }

  Widget _option((T, String) option) {
    final (value, label) = option;
    final isSelected = value == selected;
    final isDisabled = disabled.contains(value);

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: !isDisabled,
      child: Material(
        color: isSelected ? AppColors.primarySoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
          side: isSelected
              ? const BorderSide(color: AppColors.primary, width: 2)
              : const BorderSide(color: AppColors.inputBorder, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isDisabled ? null : () => onChanged(value),
          child: SizedBox(
            height: AppSpacing.toggleHeight,
            child: Center(
              child: Text(
                label,
                style: AppTextStyles.control.copyWith(
                  color: isSelected
                      ? AppColors.primaryDark
                      : isDisabled
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
