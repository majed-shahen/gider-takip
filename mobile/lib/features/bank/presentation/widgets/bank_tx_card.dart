import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/bank_transaction.dart';
import 'bank_format.dart';
import '../../../../core/l10n/l10n.dart';

/// One detected purchase on BankAlert: merchant, amount, "8 Aralık 15:58 ·
/// Ziraat Bankası", the suggested category, and Kaydet / Yoksay. An
/// online-payment code SMS gets the "Online ödeme (onay kodu)" tag.
class BankTxCard extends StatelessWidget {
  const BankTxCard({
    super.key,
    required this.tx,
    required this.onSave,
    required this.onIgnore,
    this.busy = false,
  });

  final BankTransaction tx;
  final VoidCallback onSave;
  final VoidCallback onIgnore;

  /// Disables the buttons while this card is being saved / ignored.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final category = tx.suggestedCategory;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile.icon(category.icon, colors: category.colors),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tx.title, style: AppTextStyles.bodyStrong),
                      Text(
                        '${bankDateLabel(tx.occurredAt)} · ${tx.bank}',
                        style: AppTextStyles.small,
                      ),
                      Text(
                        context.l10n.bankSuggested(category.label),
                        style: AppTextStyles.small,
                      ),
                    ],
                  ),
                ),
                Text(
                  formatKurusCompact(tx.amountKurus),
                  style: AppTextStyles.bodyBold,
                ),
              ],
            ),
            if (tx.isOnlineCode) ...[
              const SizedBox(height: 10),
              const _OnlineCodeNote(),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onIgnore,
                    child: Text(context.l10n.bankIgnore),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : onSave,
                    child: Text(context.l10n.commonSave),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The payment may still fail after a code SMS: the user decides.
class _OnlineCodeNote extends StatelessWidget {
  const _OnlineCodeNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.bankOnlineCode,
            style: AppTextStyles.label.copyWith(color: AppColors.warningText),
          ),
          const SizedBox(height: 2),
          Text(
            context.l10n.bankOnlineCodeInfo,
            style: AppTextStyles.small.copyWith(
              color: AppColors.warningTextStrong,
            ),
          ),
        ],
      ),
    );
  }
}
