import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/l10n/l10n.dart';

/// Task 38: who pays what for a receipt, one row per person ("Sen ₺14,00",
/// "Muhammed ₺40,00", ...), after the discount; with [showTotal] a
/// "Toplam" row (the rows' sum) under them.
class PersonTotals extends StatelessWidget {
  const PersonTotals({super.key, required this.rows, this.showTotal = true});

  /// (name, kuruş) in the order to show.
  final List<(String, int)> rows;
  final bool showTotal;

  @override
  Widget build(BuildContext context) {
    final total = rows.fold(0, (sum, row) => sum + row.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, kurus) in rows)
          _line(name, kurus, AppTextStyles.labelRegular),
        if (showTotal)
          _line(context.l10n.onboardingTotal, total, AppTextStyles.bodyStrong),
      ],
    );
  }

  Widget _line(String label, int kurus, TextStyle style) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        Text(formatKurus(kurus), style: style),
      ],
    ),
  );
}
