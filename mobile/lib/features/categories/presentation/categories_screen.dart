import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../budget/providers/budget_providers.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../providers/categories_providers.dart';
import 'widgets/category_form_sheet.dart';
import '../../../core/l10n/l10n.dart';

/// Profil → Kategoriler (task 39): the built-ins (locked) and my own
/// categories, which can be created, edited and deleted.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  static const double _gap = 18;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(customCategoriesProvider);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingBottom,
          ),
          children: [
            _buildHeader(context),
            const SizedBox(height: _gap),
            Text(context.l10n.categoryMine, style: AppTextStyles.label),
            const SizedBox(height: 10),
            AsyncStateView(
              values: [state],
              onRetry: () => ref.invalidate(customCategoriesProvider),
              builder: (context) => _buildCustom(context, ref),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showCategoryFormSheet(context),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTextStyles.bodyStrong,
                ),
                child: Text(context.l10n.categoryNew),
              ),
            ),
            const SizedBox(height: _gap),
            Text(context.l10n.categoryBuiltIn, style: AppTextStyles.label),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  for (final c in ExpenseCategory.builtIns)
                    _CategoryRow(
                      category: c,
                      trailing: Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: AppColors.textSecondary,
                        semanticLabel: context.l10n.categoryCannotChange,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustom(BuildContext context, WidgetRef ref) {
    final custom = ref.watch(loadedCustomCategoriesProvider);
    if (custom.isEmpty) {
      return Text(context.l10n.categoryNoneYet, style: AppTextStyles.small);
    }
    return Card(
      child: Column(
        children: [
          for (final c in custom)
            _CategoryRow(
              category: c,
              onTap: () => _edit(context, ref, c),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                color: AppColors.danger,
                tooltip: context.l10n.commonDelete,
                onPressed: () => _delete(context, ref, c),
              ),
            ),
        ],
      ),
    );
  }

  /// Edits [category]; loaded expenses and limits still carry its old name
  /// and look, so they reload.
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ExpenseCategory category,
  ) async {
    final saved = await showCategoryFormSheet(context, existing: category);
    if (saved == null) return;
    reloadExpenses(ref);
    ref.invalidate(budgetLimitsProvider);
  }

  /// Warns how many expenses move to Diğer, then deletes (one server
  /// transaction: delete_category) and reloads what used the category.
  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ExpenseCategory category,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(customCategoriesProvider.notifier);
    try {
      final count = await ref
          .read(categoryRepositoryProvider)
          .countExpenses(category.id!);
      if (!context.mounted) return;
      final confirmed = await showConfirmDialog(
        context,
        title: context.l10n.categoryDeleteQuestion(category.label),
        message: count == 0
            ? context.l10n.categoryNoExpenses
            : context.l10n.categoryMoveToOther(count),
        action: context.l10n.commonDelete,
        danger: true,
      );
      if (!confirmed) return;
      await notifier.remove(category);
    } catch (error) {
      // Logged by the repository.
      messenger.showSnackBar(
        SnackBar(content: Text(saveErrorMessageFor(error))),
      );
      return;
    }
    reloadExpenses(ref);
    ref.invalidate(budgetLimitsProvider);
    messenger.showSnackBar(
      SnackBar(content: Text(currentL10n.categoryDeleted)),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: context.l10n.commonBack,
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.profile),
        ),
        Expanded(
          child: Text(
            context.l10n.profileCategories,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        // Same width as the back button so the title stays centered.
        const SizedBox(width: AppSpacing.minTouch),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.trailing,
    this.onTap,
  });

  final ExpenseCategory category;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            IconTile.icon(category.icon, colors: category.colors),
            const SizedBox(width: 12),
            Expanded(child: Text(category.label, style: AppTextStyles.body)),
            SizedBox(
              width: AppSpacing.minTouch,
              height: AppSpacing.minTouch,
              child: Center(child: trailing),
            ),
          ],
        ),
      ),
    );
  }
}
