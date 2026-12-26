import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/merchant_logo.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/data/expense_actions.dart';
import '../../expenses/presentation/expense_delete.dart';
import '../../expenses/presentation/widgets/expense_detail_sheet.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/data/group.dart';
import '../../groups/providers/groups_providers.dart';
import '../data/saved_receipt.dart';
import '../data/scanned_receipt.dart';
import '../providers/scan_providers.dart';
import 'widgets/category_tag.dart';
import 'widgets/person_totals.dart';
import 'widgets/receipt_photo_viewer.dart';
import '../../../core/l10n/l10n.dart';

/// Everything about a saved receipt (Geçmiş or Home → tap a receipt row):
/// shop, date, photo, every item with its category and Ben / Ortak, the
/// discount, the total, the Ben / Ortak split and what it adds to each of
/// my budget categories. Read-only.
class ReceiptDetailScreen extends ConsumerWidget {
  const ReceiptDetailScreen({
    super.key,
    required this.receiptId,
    this.expenseId,
  });

  final String receiptId;

  /// The expense row that opened it: its side can be deleted (Sil) when
  /// allowed (my receipt expense, or the group side I paid).
  final String? expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(savedReceiptProvider(receiptId));
    final expense = ref
        .watch(loadedExpensesProvider)
        .where((e) => e.id == expenseId)
        .firstOrNull;
    final canDelete =
        expense != null &&
        expenseActions(expense, ref.watch(authProvider)?.id) ==
            ExpenseActions.delete;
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
            Row(
              children: [
                AppIconButton(
                  icon: Icons.arrow_back,
                  semanticLabel: context.l10n.commonBack,
                  onTap: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.history),
                ),
                Expanded(
                  child: Text(
                    context.l10n.sourceReceiptShort,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.sectionTitle,
                  ),
                ),
                if (canDelete)
                  AppIconButton(
                    icon: Icons.delete_outline,
                    semanticLabel: context.l10n.commonDelete,
                    onTap: () async {
                      final router = GoRouter.of(context);
                      final deleted = await confirmAndDeleteExpense(
                        context,
                        ref,
                        expense,
                      );
                      // Back to the list (the receipt may be gone).
                      if (!deleted || !context.mounted) return;
                      router.canPop()
                          ? router.pop()
                          : router.go(AppRoutes.history);
                    },
                  )
                else
                  const SizedBox(width: AppSpacing.minTouch),
              ],
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            AsyncStateView(
              values: [state],
              onRetry: () => ref.invalidate(savedReceiptProvider(receiptId)),
              builder: (context) =>
                  _Content(receiptId: receiptId, saved: state.requireValue),
            ),
          ],
        ),
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.receiptId, required this.saved});

  final String receiptId;
  final SavedReceipt saved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = saved.receipt;
    final imagePath = saved.imagePath;
    final parts = _myCategoryParts(ref, receiptId);
    final persons = saved.personTotals;
    final me = ref.watch(authProvider)?.id;
    final group = groupById(
      ref.watch(myGroupsProvider).value ?? const [],
      saved.groupId,
    );
    String ownerOf(ScannedItem item) => itemOwnerLabel(
      item,
      groupMemberIds: saved.groupMemberIds,
      me: me,
      nameOf: (id) =>
          group?.memberOf(id)?.displayName ?? context.l10n.receiptMember,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(receipt: receipt),
        if (imagePath != null) _Photo(imagePath: imagePath),
        const SizedBox(height: AppSpacing.sectionGap),
        Text(context.l10n.receiptItems, style: AppTextStyles.label),
        const SizedBox(height: 10),
        _Card(
          children: [
            for (final item in receipt.items)
              _ItemRow(item: item, owner: ownerOf(item)),
          ],
        ),
        const SizedBox(height: 12),
        if (receipt.discountKurus > 0)
          _AmountLine(
            label: context.l10n.receiptDiscount,
            amount: '−${formatKurus(receipt.discountKurus)}',
          ),
        _AmountLine(
          label: context.l10n.onboardingTotal,
          amount: formatKurus(receipt.totalKurus),
          strong: true,
        ),
        // With a group side (task 38): what each person pays, as saved,
        // me first. "Toplam" is right above, so no second one.
        if (persons.isNotEmpty) ...[
          const SizedBox(height: 8),
          PersonTotals(
            showTotal: false,
            rows: [
              if (persons[me] case final mine?) (context.l10n.commonYou, mine),
              // In the group's member order; unknown ids (I left) last.
              for (final m in group?.members ?? const <GroupMember>[])
                if (m.userId != me && persons.containsKey(m.userId))
                  (m.displayName, persons[m.userId]!),
              for (final e in persons.entries)
                if (e.key != me && group?.memberOf(e.key) == null)
                  (context.l10n.receiptMember, e.value),
            ],
          ),
        ],
        _CategoryParts(parts: parts),
      ],
    );
  }
}

/// Logo or badge, shop, "16 Kas 2026 · 6 ürün", total.
class _Header extends StatelessWidget {
  const _Header({required this.receipt});

  final ScannedReceipt receipt;

  static const double _logoSize = 48;

  @override
  Widget build(BuildContext context) {
    final badge = receipt.badge;
    final date = receipt.purchasedAt;
    final count = context.l10n.receiptItemCount(receipt.items.length);
    return Row(
      children: [
        MerchantLogo(
          merchant: receipt.merchant,
          badge: badge,
          size: _logoSize,
          fallback: badge != null && badge.isNotEmpty
              ? IconTile.text(
                  badge,
                  colors: CategoryColor.market,
                  size: _logoSize,
                )
              : const IconTile.icon(
                  Icons.receipt_long_outlined,
                  colors: CategoryColor.market,
                  size: _logoSize,
                ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(receipt.merchant, style: AppTextStyles.sectionTitleSmall),
              Text(
                date == null ? count : '${formatDate(date)} · $count',
                style: AppTextStyles.labelRegular,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(formatKurus(receipt.totalKurus), style: AppTextStyles.headline),
      ],
    );
  }
}

/// The photo from the private bucket through a short-lived link. Nothing
/// while it loads or when it can't be shown. Tap → full screen with zoom.
class _Photo extends ConsumerWidget {
  const _Photo({required this.imagePath});

  final String imagePath;

  static const double _height = 160;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(receiptPhotoUrlProvider(imagePath)).value;
    if (url == null) return const SizedBox.shrink();
    final image = NetworkImage(url);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sectionGap),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        child: GestureDetector(
          onTap: () => showReceiptPhoto(context, image),
          child: Image(
            image: image,
            height: _height,
            fit: BoxFit.cover,
            semanticLabel: context.l10n.receiptPhoto,
            // Failed to load (expired link, offline): just no photo.
            errorBuilder: (context, error, stack) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            child,
          ],
        ],
      ),
    );
  }
}

/// "Süt 1L · ₺38,50", its category and who it is for ([owner]: Ben, Ortak
/// or names).
class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.owner});

  final ScannedItem item;
  final String owner;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.name} · ${formatKurus(item.totalKurus)}',
                  style: AppTextStyles.bodyStrong,
                ),
                const SizedBox(height: 4),
                CategoryTag(item.category),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              owner,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.small.copyWith(
                fontWeight: FontWeight.w600,
                color: item.shared ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountLine extends StatelessWidget {
  const _AmountLine({
    required this.label,
    required this.amount,
    this.strong = false,
  });

  final String label;
  final String amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? AppTextStyles.bodyStrong
        : AppTextStyles.labelRegular;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(amount, style: style),
        ],
      ),
    );
  }
}

/// "Bütçene etkisi": what this receipt adds to each category for me, the
/// same numbers Bütçe counts (my share of the Ortak part included).
class _CategoryParts extends StatelessWidget {
  const _CategoryParts({required this.parts});

  final Map<ExpenseCategory, int> parts;

  @override
  Widget build(BuildContext context) {
    if (parts.isEmpty) return const SizedBox.shrink();
    final sorted = parts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        Text(context.l10n.receiptBudgetImpact, style: AppTextStyles.label),
        const SizedBox(height: 10),
        _Card(
          children: [
            for (final e in sorted)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CategoryTag(e.key),
                    Text(formatKurus(e.value), style: AppTextStyles.bodyStrong),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// My amount per category from this receipt: the category parts of my
/// loaded expenses with this receipt id (my Ben expense and my share of the
/// Ortak one), the same numbers Bütçe counts.
Map<ExpenseCategory, int> _myCategoryParts(WidgetRef ref, String receiptId) {
  final parts = <ExpenseCategory, int>{};
  for (final e in ref.watch(loadedExpensesProvider)) {
    if (e.receiptId != receiptId) continue;
    e.categoryParts.forEach((category, kurus) {
      parts[category] = (parts[category] ?? 0) + kurus;
    });
  }
  return parts;
}

/// The tap action of an expense row: a receipt expense opens its receipt
/// detail (where the tapped side can be deleted); any other row opens the
/// expense detail sheet (Düzenle / Sil).
VoidCallback openExpenseAction(BuildContext context, Expense expense) {
  final receiptId = expense.receiptId;
  if (receiptId == null) return () => showExpenseDetailSheet(context, expense);
  return () => context.push(
    AppRoutes.receiptDetailPath(receiptId, expenseId: expense.id),
  );
}
