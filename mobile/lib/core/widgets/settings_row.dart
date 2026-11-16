import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// A row in a settings card, e.g. "Bütçe limitleri · 4 kategori ›".
/// Stack several inside a [Card]; set [showDivider] to false on the last.
/// A chevron is shown when the row is tappable.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.value,
    this.valueStyle,
    this.onTap,
    this.showDivider = true,
  });

  final String title;
  final String? value;

  /// Defaults to 14px secondary text; the income row uses bold amounts.
  final TextStyle? valueStyle;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.bodyStrong)),
          if (value != null) ...[
            const SizedBox(width: 12),
            Text(
              value!,
              style:
                  valueStyle ??
                  AppTextStyles.control.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
            ),
          ],
          if (onTap != null) ...[
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
