import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A yes/no dialog: true only when [action] is tapped. [danger] paints the
/// action red (leaving a group, stopping a recurring expense...).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Vazgeç'),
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
