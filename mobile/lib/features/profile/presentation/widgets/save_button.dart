import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// "Kaydet" for the Profil sheets: disabled while [saving], and the Turkish
/// error above it when the last save failed.
class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.onPressed,
    required this.saving,
    required this.failed,
  });

  /// Null disables the button (e.g. invalid amount).
  final VoidCallback? onPressed;
  final bool saving;
  final bool failed;

  static const failedMessage =
      'Kaydedilemedi. İnternet bağlantını kontrol edip tekrar dene.';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed) ...[
          Text(
            failedMessage,
            style: AppTextStyles.small.copyWith(color: AppColors.danger),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: saving ? null : onPressed,
          child: Text(saving ? 'Kaydediliyor…' : 'Kaydet'),
        ),
      ],
    );
  }
}
