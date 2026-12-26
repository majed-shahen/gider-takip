import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/errors/error_messages.dart';
import '../../../core/models/expense.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../data/expense_actions.dart';
import '../providers/expenses_provider.dart';

import 'package:go_router/go_router.dart';

import '../../../core/widgets/action_snack_bar.dart';
import '../../../core/l10n/l10n.dart';

/// The confirm dialog's title and text for deleting [expense].
/// [otherReceiptSide]: its receipt also has the other side (Ben + Ortak).
({String title, String message}) deleteConfirmText(
  Expense expense, {
  required bool otherReceiptSide,
}) {
  if (expense.groupId != null) {
    return (
      title: currentL10n.deleteSharedTitle,
      message: currentL10n.deleteSharedMessage,
    );
  }
  if (expense.receiptId != null) {
    return otherReceiptSide
        ? (
            title: currentL10n.deleteExpenseTitle,
            message: currentL10n.deleteOwnSideMessage,
          )
        : (
            title: currentL10n.deleteReceiptTitle,
            message: currentL10n.deleteReceiptMessage,
          );
  }
  return (
    title: currentL10n.deleteExpenseTitle,
    message: currentL10n.deleteNamedMessage(expense.title),
  );
}

/// A refused or failed delete, in Turkish.
String deleteErrorMessage(Object error) {
  final code = error is PostgrestException ? error.message.trim() : null;
  return switch (code) {
    'not_expense_payer' => currentL10n.deleteOnlyPayer,
    'bill_expense_use_undo' => billExpenseInfo,
    'recurring_expense_cannot_delete' => recurringExpenseInfo,
    'expense_not_found' => currentL10n.deleteGone,
    'not_a_member' => currentL10n.groupNotMember,
    _ => isNetworkError(error) ? networkErrorMessage : currentL10n.deleteFailed,
  };
}

/// Sil: asks first, deletes, then "Silindi · Geri al" (a plain personal
/// expense, [canUndoDelete]) or "Silindi.". Errors are shown as a SnackBar.
/// Returns true when it was deleted.
Future<bool> confirmAndDeleteExpense(
  BuildContext context,
  WidgetRef ref,
  Expense expense,
) async {
  final receiptId = expense.receiptId;
  final otherSide =
      receiptId != null &&
      ref
          .read(loadedExpensesProvider)
          .any((e) => e.receiptId == receiptId && e.id != expense.id);
  final text = deleteConfirmText(expense, otherReceiptSide: otherSide);
  final confirmed = await showConfirmDialog(
    context,
    title: text.title,
    message: text.message,
    action: context.l10n.commonDelete,
    danger: true,
  );
  if (!confirmed || !context.mounted) return false;

  // The app-wide messenger and container: the sheet / screen this was
  // started from may be gone when "Geri al" is tapped.
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.maybeOf(context);
  final container = ProviderScope.containerOf(context, listen: false);
  void show(SnackBar bar) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(bar);

  try {
    await container.read(expensesProvider.notifier).delete(expense);
  } catch (error) {
    show(SnackBar(content: Text(deleteErrorMessage(error))));
    return false;
  }
  if (!canUndoDelete(expense)) {
    show(SnackBar(content: Text(currentL10n.deleted)));
    return true;
  }
  showActionSnackBar(
    messenger: messenger,
    router: router,
    message: currentL10n.deleted,
    actionLabel: currentL10n.commonUndo,
    onAction: () async {
      try {
        await container.read(expensesProvider.notifier).restore(expense);
      } catch (error) {
        show(SnackBar(content: Text(saveErrorMessageFor(error))));
      }
    },
  );
  return true;
}
