import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/scroll_into_view.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../bills/presentation/widgets/undo_bill_payment.dart';
import '../../../expenses/providers/expenses_provider.dart';
import '../../data/approval.dart';
import '../../data/group.dart';
import '../../data/groups_repository.dart';
import '../../providers/groups_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Task 44b, at the top of Ortak Ev: "Onay bekleyenler" (Onayla / Reddet)
/// and "Reddedilenler" (what I entered and someone rejected: Tekrar gönder
/// / Sil — "Ödemeyi geri al" for a bill I paid — or the ledger line to
/// edit). Nothing when both are empty.
class ApprovalsSection extends ConsumerWidget {
  const ApprovalsSection({super.key, required this.groups, this.highlightKey});

  /// [ApprovalItem.key] of the card to scroll to and highlight (task 45).
  final String? highlightKey;

  /// For the names of the people (current and former members).
  final List<GroupDetails> groups;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(approvalsProvider).value ?? const [];
    final waiting = [
      for (final i in items)
        if (i.isMineToAnswer) i,
    ];
    final rejected = [
      for (final i in items)
        if (i.isRejectedOutgoing) i,
    ];
    if (waiting.isEmpty && rejected.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (waiting.isNotEmpty) ...[
          Text(
            context.l10n.approvalsWaiting,
            style: AppTextStyles.sectionTitleSmall,
          ),
          for (final item in waiting) ...[
            const SizedBox(height: _gap),
            _ApprovalCard(
              item: item,
              name: _nameOf(item),
              highlighted: item.key == highlightKey,
            ),
          ],
          const SizedBox(height: 18),
        ],
        if (rejected.isNotEmpty) ...[
          Text(
            context.l10n.approvalsRejected,
            style: AppTextStyles.sectionTitleSmall,
          ),
          for (final item in rejected) ...[
            const SizedBox(height: _gap),
            _ApprovalCard(
              item: item,
              name: _nameOf(item),
              highlighted: item.key == highlightKey,
            ),
          ],
          const SizedBox(height: 18),
        ],
      ],
    );
  }

  String _nameOf(ApprovalItem item) {
    for (final g in groups) {
      if (g.group.id != item.groupId) continue;
      final name = g.memberOf(item.otherId)?.displayName;
      if (name != null) return name;
    }
    return currentL10n.approvalsSomeMember;
  }
}

/// "Ahmet ekledi · BİM", my amount, and the buttons for this part.
class _ApprovalCard extends ConsumerStatefulWidget {
  const _ApprovalCard({
    required this.item,
    required this.name,
    this.highlighted = false,
  });

  final bool highlighted;

  final ApprovalItem item;

  /// Incoming: who entered it. Rejected: who rejected it.
  final String name;

  @override
  ConsumerState<_ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends ConsumerState<_ApprovalCard> {
  bool _busy = false;

  ApprovalItem get _item => widget.item;

  String get _label {
    final label = _item.label.trim();
    return label.isEmpty ? context.l10n.ledgerManualLine : label;
  }

  /// What the part means for me.
  String get _amountText {
    final amount = formatKurus(_item.amountKurus);
    if (_item.isRejectedOutgoing) {
      return _item.kind == ApprovalKind.expense && !_item.iOwe
          ? context.l10n.approvalNameAmount(
              widget.name.split(' ').first,
              amount,
            )
          : amount;
    }
    return switch ((_item.kind, _item.iOwe)) {
      (ApprovalKind.expense, true) => context.l10n.expenseYourShare(amount),
      (ApprovalKind.expense, false) => context.l10n.approvalYouPaid(amount),
      (ApprovalKind.ledger, true) => context.l10n.approvalYouOwe(amount),
      (ApprovalKind.ledger, false) => context.l10n.approvalOwesYou(amount),
    };
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(groupErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reason = await showRejectReasonSheet(context);
    if (reason == null || !mounted) return;
    await _run(
      () => respondToApproval(ref, _item, approve: false, reason: reason),
    );
  }

  Future<void> _delete() => _run(
    () => ref
        .read(expensesProvider.notifier)
        .deleteById(_item.id, group: true, receiptId: _item.receiptId),
  );

  /// A bill I paid (task 50): its expense can't be deleted with Sil, but
  /// the payment can be undone.
  Future<void> _undoBill() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await confirmUndoBillPayment(context, ref, _item.billId!);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open() {
    final receipt = _item.receiptId;
    if (receipt != null) {
      context.push(AppRoutes.receiptDetailPath(receipt));
    } else if (_item.kind == ApprovalKind.ledger && _item.otherId != null) {
      context.push(AppRoutes.ledgerPath(_item.groupId, _item.otherId!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rejected = _item.isRejectedOutgoing;
    final reason = _item.rejectReason;
    final card = Material(
      color: rejected ? AppColors.dangerSoft : AppColors.warningSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: widget.highlighted
            ? const BorderSide(color: AppColors.primary, width: 2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                rejected
                    ? context.l10n.approvalRejectedBy(widget.name, _label)
                    : context.l10n.approvalAddedBy(widget.name, _label),
                style: AppTextStyles.bodyStrong,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                _amountText,
                style: AppTextStyles.label.copyWith(
                  color: rejected
                      ? AppColors.dangerText
                      : AppColors.warningTextStrong,
                ),
              ),
              if (rejected && reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  context.l10n.approvalReason(reason),
                  style: AppTextStyles.small,
                ),
              ],
              const SizedBox(height: 8),
              // Wrap: long button texts move to a second line on a narrow
              // screen or with a large font.
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 4,
                children: _buttons(),
              ),
            ],
          ),
        ),
      ),
    );
    return ScrollIntoView(active: widget.highlighted, child: card);
  }

  List<Widget> _buttons() {
    if (!_item.isRejectedOutgoing) {
      return [
        TextButton(
          onPressed: _busy ? null : _reject,
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(context.l10n.approvalReject),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run(() => respondToApproval(ref, _item, approve: true)),
          child: Text(context.l10n.approvalApprove),
        ),
      ];
    }
    if (_item.kind == ApprovalKind.ledger) {
      // Edit (sends it again) or delete it in the Hesap defteri.
      return [
        TextButton(
          onPressed: _open,
          child: Text(context.l10n.approvalEditInLedger),
        ),
      ];
    }
    final isBill = _item.billId != null;
    return [
      TextButton(
        onPressed: _busy ? null : (isBill ? _undoBill : _delete),
        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
        child: Text(
          isBill ? context.l10n.billUndoPayment : context.l10n.commonDelete,
        ),
      ),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _run(() => resubmitRejectedExpense(ref, _item)),
        child: Text(context.l10n.approvalResend),
      ),
    ];
  }
}

/// "Reddet": an optional reason. Null when closed; '' without a reason.
Future<String?> showRejectReasonSheet(BuildContext context) =>
    showAppBottomSheet<String>(
      context: context,
      builder: (_) => const _RejectSheet(),
    );

class _RejectSheet extends StatefulWidget {
  const _RejectSheet();

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _reason = TextEditingController();

  /// reject_reason's limit (0024).
  static const _maxReason = 200;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.approvalReject, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(context.l10n.approvalRejectInfo, style: AppTextStyles.small),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: _maxReason,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.approvalReasonLabel,
              hintText: context.l10n.approvalReasonHint,
            ),
          ),
          const SizedBox(height: 12),
          SaveButton(
            label: context.l10n.approvalReject,
            saving: false,
            onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          ),
        ],
      ),
    );
  }
}
