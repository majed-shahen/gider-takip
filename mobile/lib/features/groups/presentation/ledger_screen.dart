import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/group.dart';
import '../data/groups_repository.dart';
import '../data/approval.dart';
import '../data/ledger.dart';
import '../providers/groups_providers.dart';
import 'widgets/ledger_entry_sheet.dart';
import 'widgets/ledger_format.dart';
import '../../../core/l10n/l10n.dart';

/// Hesap defteri (task 42): every line between me and [otherId] in
/// [groupId], like the paper notebook. Green: they owe me; red: I owe
/// them. The one who is owed ticks ✓ when a line is paid; a paid line
/// stays (dimmed). Months newest first, past months collapsed.
class LedgerScreen extends ConsumerWidget {
  const LedgerScreen({super.key, required this.groupId, required this.otherId});

  final String groupId;
  final String otherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authProvider)?.id ?? '';
    final key = (groupId: groupId, otherId: otherId);
    final linesState = ref.watch(ledgerProvider(key));
    GroupDetails? details;
    for (final g in ref.watch(myGroupsProvider).value ?? const []) {
      if (g.group.id == groupId) details = g;
    }
    final other = _member(details, otherId);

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
                      : context.go(AppRoutes.groupDetailPath(groupId)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        context.l10n.ledgerTitle,
                        style: AppTextStyles.sectionTitle,
                      ),
                      Text(
                        other?.displayName ?? '',
                        style: AppTextStyles.small,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8 + AppSpacing.minTouch),
              ],
            ),
            const SizedBox(height: 16),
            AsyncStateView(
              values: [linesState],
              onRetry: () => ref.invalidate(ledgerProvider(key)),
              builder: (context) => _LedgerBody(
                ledgerKey: key,
                lines: linesState.requireValue,
                me: me,
                other: other,
                canWrite:
                    details?.currentMembers.any((m) => m.userId == me) ?? false,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static GroupMember? _member(GroupDetails? details, String userId) {
    for (final m in details?.members ?? const <GroupMember>[]) {
      if (m.userId == userId) return m;
    }
    return null;
  }
}

class _LedgerBody extends ConsumerWidget {
  const _LedgerBody({
    required this.ledgerKey,
    required this.lines,
    required this.me,
    required this.other,
    required this.canWrite,
  });

  final LedgerKey ledgerKey;
  final List<LedgerLine> lines;
  final String me;
  final GroupMember? other;

  /// I'm a current member (a former one can only look).
  final bool canWrite;

  String get _otherName => other?.displayName ?? currentL10n.memberFormer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = pairBalance(lines, me);
    final months = ledgerMonths(lines);
    final canAdd = canWrite && (other?.isCurrent ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Box(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.ledgerWith(_otherName),
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 6),
              Text(
                pairBalanceText(balance),
                style: AppTextStyles.amountMedium.copyWith(
                  color: balance == 0
                      ? AppColors.primary
                      : pairBalanceColor(balance),
                ),
              ),
            ],
          ),
        ),
        if (canAdd) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => showLedgerEntrySheet(
              context,
              ledgerKey: ledgerKey,
              otherName: _otherName,
            ),
            icon: const Icon(Icons.add),
            label: Text(context.l10n.ledgerAddLine),
          ),
        ],
        const SizedBox(height: 16),
        if (months.isEmpty)
          EmptyState(
            icon: Icons.menu_book_outlined,
            title: context.l10n.ledgerEmptyTitle,
            message: context.l10n.ledgerEmptyMessage,
          )
        else
          for (final (i, m) in months.indexed) ...[
            _Box(
              child: ExpansionTile(
                // The newest month open, past months collapsed.
                initiallyExpanded: i == 0,
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                title: Text(
                  formatMonth(m.month),
                  style: AppTextStyles.bodyStrong,
                ),
                children: [
                  for (final line in m.lines)
                    _LineRow(
                      line: line,
                      me: me,
                      otherName: _otherName,
                      canToggle: canWrite && line.canTogglePaid(me),
                      onToggle: () => _toggle(context, ref, line),
                      onTap: () => _open(context, ref, line),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    LedgerLine line,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await setLedgerLinePaid(ref, ledgerKey, line, paid: !line.paid);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(groupErrorMessage(error))));
    }
  }

  /// A receipt line opens Fiş detail; my unpaid manual line its editor;
  /// anything else a short detail sheet.
  void _open(BuildContext context, WidgetRef ref, LedgerLine line) {
    final receiptId = line.receiptId;
    if (receiptId != null) {
      context.push(AppRoutes.receiptDetailPath(receiptId));
      return;
    }
    if (canWrite && line.canEdit(me)) {
      showLedgerEntrySheet(
        context,
        ledgerKey: ledgerKey,
        otherName: _otherName,
        existing: line,
      );
      return;
    }
    int? total;
    for (final e in ref.read(loadedExpensesProvider)) {
      if (e.id == line.expenseId) total = e.amountKurus;
    }
    final payer = line.owedToMe(me) ? context.l10n.commonYou : _otherName;
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPaddingH,
          0,
          AppSpacing.screenPaddingH,
          AppSpacing.sectionGap,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line.title, style: AppTextStyles.sectionTitle),
            const SizedBox(height: 4),
            Text(formatDate(line.date), style: AppTextStyles.small),
            const SizedBox(height: AppSpacing.sectionGap),
            if (line.kind == LedgerKind.expense) ...[
              _InfoRow(context.l10n.ledgerPayer, payer),
              if (total != null)
                _InfoRow(context.l10n.onboardingTotal, formatKurus(total)),
            ],
            if (line.kind == LedgerKind.payment)
              _InfoRow(context.l10n.ledgerPayer, payer),
            _InfoRow(context.l10n.commonAmount, formatKurus(line.amountKurus)),
            if (line.paid)
              _InfoRow(context.l10n.ledgerStatus, context.l10n.ledgerPaid),
          ],
        ),
      ),
    );
  }
}

/// Date · label · amount (green / red) · ✓.
class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.me,
    required this.otherName,
    required this.canToggle,
    required this.onToggle,
    required this.onTap,
  });

  final LedgerLine line;
  final String me;
  final String otherName;
  final bool canToggle;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  static const double _dateWidth = 52;

  @override
  Widget build(BuildContext context) {
    final isPayment = line.kind == LedgerKind.payment;
    final subtitle = isPayment
        ? (line.owedToMe(me)
              ? context.l10n.ledgerYouPaid
              : context.l10n.ledgerOtherPaid(otherName))
        : line.subtitle;
    final reason = line.rejectReason;
    final status = switch (line.approval) {
      ApprovalState.approved => null,
      ApprovalState.pending => context.l10n.approvalPending,
      ApprovalState.rejected =>
        reason == null || reason.isEmpty
            ? context.l10n.approvalRejected
            : context.l10n.approvalRejectedReason(reason),
    };
    final amountColor = isPayment
        ? AppColors.textSecondary
        : owedColor(toMe: line.owedToMe(me));

    return Opacity(
      // A paid line stays, dimmed.
      opacity: line.paid ? 0.5 : 1,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                width: _dateWidth,
                child: Text(
                  formatDayMonth(line.date),
                  style: AppTextStyles.caption,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.title,
                      style: AppTextStyles.bodyStrong,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null)
                      Text(subtitle, style: AppTextStyles.small),
                    // Task 44b: listed, but counts only once approved.
                    if (status != null)
                      Text(
                        status,
                        style: AppTextStyles.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: line.approval == ApprovalState.rejected
                              ? AppColors.dangerText
                              : AppColors.warningText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                // A paid (dimmed) line keeps its sign; a payment has none.
                isPayment
                    ? formatKurus(line.amountKurus)
                    : signedOwed(line.amountKurus, toMe: line.owedToMe(me)),
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w700,
                  color: amountColor,
                ),
              ),
              if (isPayment)
                const SizedBox(width: AppSpacing.minTouch)
              else
                IconButton(
                  tooltip: !line.counts
                      ? context.l10n.ledgerMarkAfterApproval
                      : line.paid
                      ? context.l10n.ledgerMarkUnpaid
                      : context.l10n.ledgerMarkPaid,
                  onPressed: canToggle ? onToggle : null,
                  icon: Icon(
                    line.paid
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                  ),
                  color: AppColors.primary,
                  // Task 45: greyed while waiting for approval / rejected
                  // (and wherever it can't be tapped).
                  disabledColor: AppColors.inputBorder,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.body)),
          Text(value, style: AppTextStyles.bodyStrong),
        ],
      ),
    );
  }
}

/// A white bordered card, like Ortak Ev's.
class _Box extends StatelessWidget {
  const _Box({required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
