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

/// The confirm dialog's title and text for deleting [expense].
/// [otherReceiptSide]: its receipt also has the other side (Ben + Ortak).
({String title, String message}) deleteConfirmText(
  Expense expense, {
  required bool otherReceiptSide,
}) {
  if (expense.groupId != null) {
    return (
      title: 'Ortak gider silinsin mi?',
      message: 'Grup bakiyeleri değişecek.',
    );
  }
  if (expense.receiptId != null) {
    return otherReceiptSide
        ? (
            title: 'Gider silinsin mi?',
            message: 'Sadece senin kısmın silinir; ortak kısım grupta kalır.',
          )
        : (
            title: 'Fiş silinsin mi?',
            message: 'Fiş, ürünleri ve fotoğrafı silinir.',
          );
  }
  return (
    title: 'Gider silinsin mi?',
    message: '"${expense.title}" silinecek.',
  );
}

/// A refused or failed delete, in Turkish.
String deleteErrorMessage(Object error) {
  final code = error is PostgrestException ? error.message.trim() : null;
  return switch (code) {
    'not_expense_payer' => 'Sadece ödeyen silebilir.',
    'bill_expense_use_undo' => billExpenseInfo,
    'recurring_expense_cannot_delete' => recurringExpenseInfo,
    'expense_not_found' => 'Bu gider artık yok.',
    'not_a_member' => 'Artık bu grubun üyesi değilsin.',
    _ =>
      isNetworkError(error) ? networkErrorMessage : 'Silinemedi. Tekrar dene.',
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
    action: 'Sil',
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
    show(const SnackBar(content: Text('Silindi.')));
    return true;
  }
  showActionSnackBar(
    messenger: messenger,
    router: router,
    message: 'Silindi',
    actionLabel: 'Geri al',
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
