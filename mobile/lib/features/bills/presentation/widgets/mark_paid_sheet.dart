import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/bill.dart';
import '../../providers/bills_providers.dart';

/// Bottom sheet for an unpaid bill with "Ödendi olarak işaretle".
/// After marking, a SnackBar offers "Geri al".
Future<void> showMarkPaidSheet(BuildContext context, Bill bill) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) => _MarkPaidSheet(bill: bill, screenContext: context),
  );
}

class _MarkPaidSheet extends ConsumerWidget {
  const _MarkPaidSheet({required this.bill, required this.screenContext});

  final Bill bill;

  /// The Bills screen; the SnackBar is shown there, not in the sheet.
  final BuildContext screenContext;

  void _markPaid(BuildContext sheetContext, WidgetRef ref) {
    // Kept so "Geri al" still works after this sheet is closed.
    final notifier = ref.read(billsProvider.notifier);
    notifier.markPaid(bill.id);
    Navigator.of(sheetContext).pop();

    ScaffoldMessenger.of(screenContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${bill.type.label} ödendi'),
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => notifier.undoMarkPaid(bill.id),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile.icon(bill.type.icon, colors: bill.type.colors),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bill.type.label, style: AppTextStyles.sectionTitle),
                    Text(
                      'Son ödeme ${formatTrDate(bill.dueDate)}',
                      style: AppTextStyles.small,
                    ),
                  ],
                ),
              ),
              Text(
                formatKurus(bill.amountKurus),
                style: AppTextStyles.amountSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          FilledButton(
            onPressed: () => _markPaid(context, ref),
            child: const Text('Ödendi olarak işaretle'),
          ),
        ],
      ),
    );
  }
}
