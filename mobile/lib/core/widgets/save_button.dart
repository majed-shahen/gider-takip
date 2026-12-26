import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../l10n/l10n.dart';

/// "Kaydet" for bottom sheets: disabled while [saving], and [errorText]
/// above it when the last save failed (e.g. no internet).
class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.onPressed,
    required this.saving,
    this.errorText,
    this.label,
  });

  /// Null disables the button (e.g. invalid amount).
  final VoidCallback? onPressed;
  final bool saving;
  final String? errorText;

  /// The button text, e.g. "Kaydet ve böl"; null: "Kaydet".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final error = errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Text(
            error,
            style: AppTextStyles.small.copyWith(color: AppColors.danger),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: saving ? null : onPressed,
          child: Text(
            saving
                ? context.l10n.commonSaving
                : label ?? context.l10n.commonSave,
          ),
        ),
      ],
    );
  }
}
