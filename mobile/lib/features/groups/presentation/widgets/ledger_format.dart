import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money_format.dart';

/// Hesap defteri colors (task 42): green when the other person owes me,
/// red when I owe them. No +/− signs.
Color owedColor({required bool toMe}) =>
    toMe ? AppColors.primary : AppColors.danger;

/// "sana ₺275" (they owe me), "senden ₺120" (I owe them), "Hesap kapandı".
String pairBalanceText(int balance) => switch (balance) {
  > 0 => 'sana ${formatKurusCompact(balance)}',
  < 0 => 'senden ${formatKurusCompact(-balance)}',
  _ => 'Hesap kapandı',
};

Color pairBalanceColor(int balance) =>
    balance == 0 ? AppColors.textSecondary : owedColor(toMe: balance > 0);
