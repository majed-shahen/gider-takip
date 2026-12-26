import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/l10n/l10n.dart';

/// Hesap defteri colors (task 42): green when the other person owes me,
/// red when I owe them, each with its sign too (+ / −).
Color owedColor({required bool toMe}) =>
    toMe ? AppColors.primary : AppColors.danger;

/// The real minus sign (U+2212), not a hyphen.
const minusSign = '\u2212';

/// "+₺216,26" (they owe me) / "−₺88,04" (I owe them), from a positive
/// [kurus]; [compact] hides ",00".
String signedOwed(int kurus, {required bool toMe, bool compact = false}) =>
    '${toMe ? '+' : minusSign}'
    '${compact ? formatKurusCompact(kurus) : formatKurus(kurus)}';

/// "sana +₺275" (they owe me), "senden −₺120" (I owe them), "Hesap
/// kapandı".
String pairBalanceText(int balance) => switch (balance) {
  > 0 => currentL10n.ledgerYouAreOwed(
    signedOwed(balance, toMe: true, compact: true),
  ),
  < 0 => currentL10n.approvalYouOwe(
    signedOwed(-balance, toMe: false, compact: true),
  ),
  _ => currentL10n.ledgerClosed,
};

Color pairBalanceColor(int balance) =>
    balance == 0 ? AppColors.textSecondary : owedColor(toMe: balance > 0);
