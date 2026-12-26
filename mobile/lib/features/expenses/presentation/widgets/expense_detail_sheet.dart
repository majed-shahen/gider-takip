import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/models/expense.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/expense_leading_tile.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../groups/data/group.dart';
import '../../../groups/providers/groups_providers.dart';
import '../../data/expense_actions.dart';
import '../expense_delete.dart';
import '../../../../core/l10n/l10n.dart';

/// Tapping an expense row that isn't a receipt (Geçmiş, Home): what it is,
/// and Düzenle / Sil when allowed ([expenseActions]).
Future<void> showExpenseDetailSheet(BuildContext context, Expense expense) =>
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => ExpenseDetailSheet(expense: expense),
    );

class ExpenseDetailSheet extends ConsumerWidget {
  const ExpenseDetailSheet({super.key, required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = expenseActions(expense, ref.watch(authProvider)?.id);
    final groups = ref.watch(myGroupsProvider).value ?? const [];
    final groupName = groupById(groups, expense.groupId)?.group.name;
    final share = expense.shareKurus;
    final note = expense.note;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.screenPaddingH,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExpenseLeadingTile(expense),
              const SizedBox(width: 12),
              Expanded(
                child: Text(expense.title, style: AppTextStyles.sectionTitle),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Text(
            formatKurus(expense.amountKurus),
            style: AppTextStyles.amountMedium,
          ),
          if (share != null) ...[
            const SizedBox(height: 4),
            Text(
              context.l10n.expenseYourShare(formatKurus(share)),
              style: AppTextStyles.small,
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          _Line(
            label: context.l10n.commonCategory,
            value: expense.category.label,
          ),
          _Line(
            label: context.l10n.commonDate,
            value: formatDate(expense.date),
          ),
          _Line(
            label: context.l10n.expenseSourceLabel,
            value: expense.source.label,
          ),
          if (groupName != null)
            _Line(label: context.l10n.commonGroup, value: groupName),
          if (note != null && note != expense.title)
            _Line(label: context.l10n.commonNote, value: note),
          const SizedBox(height: AppSpacing.sectionGap),
          ..._actions(context, ref, actions),
        ],
      ),
    );
  }

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    ExpenseActions actions,
  ) {
    final delete = FilledButton(
      style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
      onPressed: () => _delete(context, ref),
      child: Text(context.l10n.commonDelete),
    );
    return switch (actions) {
      ExpenseActions.editAndDelete => [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(AppRoutes.editExpensePath(expense.id));
                },
                child: Text(context.l10n.commonEdit),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: delete),
          ],
        ),
      ],
      ExpenseActions.delete => [delete],
      ExpenseActions.billInfo => [
        Text(billExpenseInfo, style: AppTextStyles.small),
      ],
      ExpenseActions.recurringInfo => [
        Text(recurringExpenseInfo, style: AppTextStyles.small),
      ],
      ExpenseActions.none => const [],
    };
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final deleted = await confirmAndDeleteExpense(context, ref, expense);
    if (deleted && navigator.mounted) navigator.pop();
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.bodyStrong,
            ),
          ),
        ],
      ),
    );
  }
}
