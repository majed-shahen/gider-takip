import 'package:flutter/material.dart';

import '../utils/amount_check.dart';
import '../utils/money_format.dart';
import '../l10n/l10n.dart';

/// Before saving: for an unusually large amount ([isLargeAmount]) asks
/// "Tutarı kontrol et". True = save (a normal amount, or "Kaydet"); false =
/// "Düzelt" (or the dialog was dismissed): back to the form, nothing saved.
Future<bool> confirmLargeAmount(BuildContext context, int kurus) async {
  if (!isLargeAmount(kurus)) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.l10n.largeAmountTitle),
      content: Text(dialogContext.l10n.largeAmountMessage(formatKurus(kurus))),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(dialogContext.l10n.largeAmountFix),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(dialogContext.l10n.commonSave),
        ),
      ],
    ),
  );
  return result ?? false;
}
