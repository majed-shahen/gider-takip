import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../groups/data/equal_split.dart';
import '../../../groups/data/group.dart';
import '../../../groups/data/groups_repository.dart';
import '../../data/bill.dart';
import '../../providers/bills_providers.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/widgets/action_snack_bar.dart';
import '../../../../core/l10n/l10n.dart';

/// Bottom sheet for an unpaid bill with "Ödendi olarak işaretle".
/// After marking, a SnackBar offers "Geri al" (only the payer sees it, so
/// only the payer can undo a group bill, as the database requires).
/// [group]: the group of a group bill, for the split line.
Future<void> showMarkPaidSheet(
  BuildContext context,
  Bill bill, {
  GroupDetails? group,
}) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) =>
        _MarkPaidSheet(bill: bill, group: group, screenContext: context),
  );
}

class _MarkPaidSheet extends ConsumerStatefulWidget {
  const _MarkPaidSheet({
    required this.bill,
    required this.group,
    required this.screenContext,
  });

  final Bill bill;
  final GroupDetails? group;

  /// The Bills screen; the SnackBars are shown there, not in the sheet.
  final BuildContext screenContext;

  @override
  ConsumerState<_MarkPaidSheet> createState() => _MarkPaidSheetState();
}

class _MarkPaidSheetState extends ConsumerState<_MarkPaidSheet> {
  bool _saving = false;
  String? _error;

  Bill get _bill => widget.bill;

  void _showOnScreen(SnackBar snackBar) {
    ScaffoldMessenger.of(widget.screenContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  /// Bill update + expense in one transaction (mark_bill_paid). The sheet
  /// closes only once it's saved.
  Future<void> _markPaid() async {
    if (_saving) return;
    // Kept so "Geri al" still works after this sheet is closed.
    final notifier = ref.read(billsProvider.notifier);
    final messenger = ScaffoldMessenger.of(widget.screenContext);
    final router = GoRouter.maybeOf(widget.screenContext);
    setState(() => _saving = true);
    try {
      await notifier.markPaid(_bill.id);
    } catch (error) {
      // Logged by the repository.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = groupErrorMessage(error);
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();

    showActionSnackBar(
      messenger: messenger,
      router: router,
      message: context.l10n.billPaidSnack(_bill.type.label),
      actionLabel: context.l10n.commonUndo,
      onAction: () => _undo(notifier),
    );
  }

  /// "Geri al" (undo_bill_paid). The sheet is closed by then, so a failure
  /// is shown on the Bills screen.
  Future<void> _undo(BillsNotifier notifier) async {
    try {
      await notifier.undoMarkPaid(_bill.id);
    } catch (error) {
      if (!widget.screenContext.mounted) return;
      _showOnScreen(SnackBar(content: Text(groupErrorMessage(error))));
    }
  }

  /// "Kuzeykent Evi · 3 kişiye bölünür · payın ₺213,34": paying a group
  /// bill makes a group expense paid by me (leftover kuruş to me).
  String _splitLine(GroupDetails group) {
    final count = group.currentMembers.length;
    final mine = equalSplit(_bill.amountKurus, count).payer;
    return context.l10n.billSplitYourShare(
      group.group.name,
      count,
      formatKurus(mine),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              IconTile.icon(_bill.type.icon, colors: _bill.type.colors),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_bill.type.label, style: AppTextStyles.sectionTitle),
                    Text(
                      context.l10n.billsDueOn(formatDate(_bill.dueDate)),
                      style: AppTextStyles.small,
                    ),
                  ],
                ),
              ),
              Text(
                formatKurus(_bill.amountKurus),
                style: AppTextStyles.amountSmall,
              ),
            ],
          ),
          if (widget.group case final group?) ...[
            const SizedBox(height: 12),
            Text(_splitLine(group), style: AppTextStyles.small),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          if (_error != null) ...[
            Text(
              _error!,
              style: AppTextStyles.small.copyWith(color: AppColors.danger),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            onPressed: _saving ? null : _markPaid,
            child: Text(
              _saving ? context.l10n.commonSaving : context.l10n.ledgerMarkPaid,
            ),
          ),
        ],
      ),
    );
  }
}
