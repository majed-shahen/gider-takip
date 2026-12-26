import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/confirm_dialog.dart';
import '../../../groups/data/groups_repository.dart';
import '../../providers/bills_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Task 50: a group bill I added and paid myself waits for the others. If
/// it's still waiting or someone rejected it, I can undo the payment
/// (undo_bill_paid: the expense goes, the bill is unpaid again). Used from
/// the bill in Faturalar and from the rejected card in Ortak Ev.
///
/// Asks first. A failure is shown as a SnackBar on [context]'s screen.
Future<void> confirmUndoBillPayment(
  BuildContext context,
  WidgetRef ref,
  String billId,
) async {
  final ok = await showConfirmDialog(
    context,
    title: context.l10n.billUndoQuestion,
    message: context.l10n.billUndoInfo,
    action: context.l10n.commonUndo,
    danger: true,
  );
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    // From Ortak Ev the bills may not be loaded yet; undoMarkPaid only
    // changes a bill it has.
    await ref.read(billsProvider.future);
    await ref.read(billsProvider.notifier).undoMarkPaid(billId);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(currentL10n.billUndone)));
  } catch (error) {
    // Logged by the repository.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(groupErrorMessage(error))));
  }
}
