import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/money_format.dart';
import 'expense_leading_tile.dart';
import '../l10n/l10n.dart';

/// One expense row: icon tile, title + subtitle, amount on the right.
/// Meant to be stacked inside a [Card]; set [showDivider] to false on the
/// last row.
class ExpenseListTile extends StatelessWidget {
  const ExpenseListTile({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.showDivider = true,
    this.onTap,
    this.caption,
    this.captionColor = AppColors.textSecondary,
    this.verticalPadding = 12,
  });

  /// Row for an [Expense]: its [ExpenseLeadingTile] (logo, bill icon, receipt
  /// badge or category icon) on the left, and what it cost me shown as
  /// spending, e.g. "-₺183,40" (my share for a group expense).
  ExpenseListTile.fromExpense(
    Expense expense, {
    Key? key,
    required String subtitle,
    bool showDivider = true,
    VoidCallback? onTap,
  }) : this(
         key: key,
         leading: ExpenseLeadingTile(expense),
         title: expense.title,
         subtitle: subtitle,
         amount: formatKurus(-expense.myAmountKurus),
         showDivider: showDivider,
         onTap: onTap,
       );

  /// "Ortak · toplam ₺640" for a group expense (the row shows my share),
  /// null otherwise. For the subtitles on Home and Geçmiş.
  static String? sharedTotalLabel(Expense e) => e.shareKurus == null
      ? null
      : currentL10n.sharedTotalLabel(formatKurusCompact(e.amountKurus));

  final Widget leading;
  final String title;
  final String subtitle;
  final String amount;
  final bool showDivider;
  final VoidCallback? onTap;

  /// Small status line under the amount, e.g. "Ödendi", "3 gün kaldı".
  final String? caption;
  final Color captionColor;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final amountText = Text(amount, style: AppTextStyles.bodyBold);

    final row = Container(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyStrong,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (caption == null)
            amountText
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                amountText,
                Text(
                  caption!,
                  style: AppTextStyles.caption.copyWith(
                    color: captionColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
