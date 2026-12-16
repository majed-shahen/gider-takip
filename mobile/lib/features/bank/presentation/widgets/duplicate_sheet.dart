import 'package:flutter/material.dart';

import '../../../../core/models/expense.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../data/bank_transaction.dart';
import 'bank_format.dart';

/// The user's answer on the duplicate sheet.
enum DuplicateChoice { merge, separate }

/// "Bu harcama zaten kayıtlı olabilir" — docs/design/screens/BankAlert.dc.html.
/// Null when the sheet is closed without an answer.
Future<DuplicateChoice?> showDuplicateSheet(
  BuildContext context, {
  required BankTransaction tx,
  required Expense existing,
}) => showAppBottomSheet<DuplicateChoice>(
  context: context,
  builder: (_) => DuplicateSheet(tx: tx, existing: existing),
);

class DuplicateSheet extends StatelessWidget {
  const DuplicateSheet({super.key, required this.tx, required this.existing});

  final BankTransaction tx;
  final Expense existing;

  /// "ŞOK Market · 6 ürün" for a receipt, "Kafe · 14:32" otherwise.
  String get _existingLabel {
    final items = existing.receiptItems.length;
    if (items > 0) return '${existing.title} · $items ürün';
    final at = existing.date;
    return at.hour == 0 && at.minute == 0
        ? existing.title
        : '${existing.title} · ${timeLabel(at)}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.screenPaddingH,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSpacing.minTouch,
                height: AppSpacing.minTouch,
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.innerBoxRadius,
                  ),
                ),
                child: const Icon(
                  Icons.content_copy_outlined,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bu harcama zaten kayıtlı olabilir',
                  style: AppTextStyles.sectionTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Banka mesajındaki tutar, aynı gün kaydettiğin bir harcamayla '
            'eşleşiyor. Aynı harcama mı? Tek kayıt olarak birleştirebilirsin.',
            style: AppTextStyles.control.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w400,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          _CompareRow(
            label: 'Banka',
            text: '${tx.title} · ${timeLabel(tx.occurredAt)}',
            amountKurus: tx.amountKurus,
          ),
          const SizedBox(height: 8),
          _CompareRow(
            label: existing.source.shortLabel,
            text: _existingLabel,
            amountKurus: existing.amountKurus,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 18,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 6),
              Text(
                'Tutar ve gün eşleşiyor',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(DuplicateChoice.merge),
            child: const Text('Aynı harcama, birleştir'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(context).pop(DuplicateChoice.separate),
            child: const Text('Farklı harcama, ayrı ekle'),
          ),
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.text,
    required this.amountKurus,
  });

  final String label;
  final String text;
  final int amountKurus;

  static const double _labelWidth = 58;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _labelWidth,
            child: Text(
              label,
              style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.control.copyWith(
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(formatKurusCompact(amountKurus), style: AppTextStyles.bodyBold),
        ],
      ),
    );
  }
}
