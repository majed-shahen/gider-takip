import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../l10n/l10n.dart';

/// A yes/no dialog: true only when [action] is tapped. [danger] paints the
/// action red (leaving a group, stopping a recurring expense...). Without
/// [message] only the title shows; [cancel] names the other button
/// (default "Vazgeç").
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  required String action,
  String? cancel,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancel ?? dialogContext.l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: danger
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}
