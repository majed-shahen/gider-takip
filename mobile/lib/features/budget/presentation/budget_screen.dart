import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/scroll_into_view.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/dashed_border.dart';
import '../../../core/widgets/empty_state.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/budget_progress.dart';
import '../providers/budget_providers.dart';
import 'widgets/limit_sheet.dart';
import '../../../core/l10n/l10n.dart';

/// Bütçe limitleri — docs/design/screens/Budget.dc.html
class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key, this.highlightLimitId});

  /// The limit to scroll to and highlight (Bildirimler, task 45).
  final String? highlightLimitId;

  // Gap between the sections in the mockup.
  static const double _gap = 18;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Spending per limit needs both the limits and the expenses.
    final limitsState = ref.watch(budgetLimitsProvider);
    final expensesState = ref.watch(expensesProvider);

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
            AsyncStateView(
              values: [limitsState, expensesState],
              onRetry: () {
                ref.invalidate(budgetLimitsProvider);
                reloadExpenses(ref);
              },
              builder: (context) => _buildContent(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(budgetProgressProvider);
    final alert = ref.watch(budgetAlertProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (alert != null) ...[
          _AlertBanner(alert: alert),
          const SizedBox(height: _gap),
        ],
        if (progress.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: EmptyState(
              icon: Icons.savings_outlined,
              title: context.l10n.budgetEmptyTitle,
              message: context.l10n.budgetEmptyMessage,
            ),
          )
        else
          for (final (i, budget) in progress.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            ScrollIntoView(
              active: budget.limit.id == highlightLimitId,
              child: _LimitCard(
                budget: budget,
                highlighted: budget.limit.id == highlightLimitId,
                onTap: () => showLimitSheet(context, existing: budget.limit),
              ),
            ),
          ],
        const SizedBox(height: _gap),
        _AddLimitButton(onTap: () => showLimitSheet(context)),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: context.l10n.commonBack,
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            context.l10n.profileBudgetLimits,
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

/// Bar / caption color for each level.
Color budgetLevelColor(BudgetLevel level) => switch (level) {
  BudgetLevel.ok => AppColors.primary,
  BudgetLevel.warning => AppColors.warning,
  BudgetLevel.exceeded => AppColors.danger,
};

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.alert});

  final BudgetAlert alert;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.control.copyWith(
      color: AppColors.warningTextStrong,
      fontWeight: FontWeight.w400,
      height: 1.45,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: alert.name,
                    style: style.copyWith(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: alert.message),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class _LimitCard extends StatelessWidget {
  const _LimitCard({
    required this.budget,
    required this.onTap,
    this.highlighted = false,
  });

  final CategoryBudget budget;
  final bool highlighted;
  final VoidCallback onTap;

  static const double _barHeight = 10;

  @override
  Widget build(BuildContext context) {
    final level = budget.level;
    final exceeded = level == BudgetLevel.exceeded;
    final captionColor = switch (level) {
      BudgetLevel.ok => AppColors.textSecondary,
      BudgetLevel.warning => AppColors.warningText,
      BudgetLevel.exceeded => AppColors.danger,
    };
    final amountStyle = AppTextStyles.control.copyWith(
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w400,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: highlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              side: const BorderSide(color: AppColors.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(budget.name, style: AppTextStyles.bodyBold),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatKurusCompact(budget.spentKurus),
                          style: amountStyle.copyWith(
                            fontWeight: FontWeight.w700,
                            color: exceeded
                                ? AppColors.danger
                                : AppColors.textPrimary,
                          ),
                        ),
                        TextSpan(
                          text: context.l10n.budgetOfLimit(
                            formatKurusCompact(budget.limitKurus),
                          ),
                        ),
                      ],
                    ),
                    style: amountStyle,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: budget.barFill,
                minHeight: _barHeight,
                backgroundColor: AppColors.divider,
                color: budgetLevelColor(level),
                borderRadius: BorderRadius.circular(_barHeight / 2),
              ),
              const SizedBox(height: 10),
              Text(
                budget.caption,
                style: AppTextStyles.small.copyWith(
                  color: captionColor,
                  fontWeight: level == BudgetLevel.ok
                      ? FontWeight.w400
                      : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "+ Yeni limit ekle" with a dashed primary border.
class _AddLimitButton extends StatelessWidget {
  const _AddLimitButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.buttonRadius);

    return CustomPaint(
      foregroundPainter: const DashedBorderPainter(
        color: AppColors.primary,
        strokeWidth: 1.5,
        radius: AppSpacing.buttonRadius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: AppSpacing.buttonHeight,
            child: Center(
              child: Text(
                context.l10n.budgetAddLimit,
                style: AppTextStyles.button.copyWith(color: AppColors.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
