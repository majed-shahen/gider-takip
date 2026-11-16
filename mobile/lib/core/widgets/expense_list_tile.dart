import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/money_format.dart';
import 'icon_tile.dart';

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
  });

  /// Row for an [Expense]: its badge (or category icon) on the left and the
  /// amount shown as spending, e.g. "-₺183,40".
  ExpenseListTile.fromExpense(
    Expense expense, {
    Key? key,
    required String subtitle,
    bool showDivider = true,
    VoidCallback? onTap,
  }) : this(
         key: key,
         leading: expense.badge != null
             ? IconTile.text(expense.badge!, colors: expense.category.colors)
             : IconTile.icon(
                 expense.category.icon,
                 colors: expense.category.colors,
               ),
         title: expense.title,
         subtitle: subtitle,
         amount: formatKurus(-expense.amountKurus),
         showDivider: showDivider,
         onTap: onTap,
       );

  final Widget leading;
  final String title;
  final String subtitle;
  final String amount;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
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
          Text(amount, style: AppTextStyles.bodyBold),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
