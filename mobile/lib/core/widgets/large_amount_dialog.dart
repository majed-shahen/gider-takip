import 'package:flutter/material.dart';

import '../utils/amount_check.dart';
import '../utils/money_format.dart';

/// Before saving: for an unusually large amount ([isLargeAmount]) asks
/// "Tutarı kontrol et". True = save (a normal amount, or "Kaydet"); false =
/// "Düzelt" (or the dialog was dismissed): back to the form, nothing saved.
Future<bool> confirmLargeAmount(BuildContext context, int kurus) async {
  if (!isLargeAmount(kurus)) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Tutarı kontrol et'),
      content: Text('${formatKurus(kurus)} girdin. Doğru mu?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Düzelt'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
  return result ?? false;
}
