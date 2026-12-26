import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../groups/data/equal_split.dart';
import '../../../groups/data/group.dart';
import '../../../groups/data/groups_repository.dart';
import '../../../groups/presentation/widgets/payer_picker.dart';
import '../../data/bill.dart';
import '../../data/recurring_logic.dart';
import '../../providers/bills_providers.dart';
import 'day_of_month_picker.dart';
import '../../../../core/l10n/l10n.dart';

/// A shared recurring item (group rent) on Faturalar. The group owner
/// (Kurucu) changes its amount, day and payer, or stops it; other members
/// see the same details read-only (0012).
Future<void> showRecurringDetailSheet(
  BuildContext context,
  RecurringExpense item, {
  required GroupDetails group,
}) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) => RecurringDetailSheet(item: item, group: group),
  );
}

class RecurringDetailSheet extends ConsumerStatefulWidget {
  const RecurringDetailSheet({
    super.key,
    required this.item,
    required this.group,
  });

  final RecurringExpense item;
  final GroupDetails group;

  /// Shown to members who aren't the owner.
  static String get readOnlyHint => currentL10n.recurringOnlyOwner;

  @override
  ConsumerState<RecurringDetailSheet> createState() =>
      _RecurringDetailSheetState();
}

class _RecurringDetailSheetState extends ConsumerState<RecurringDetailSheet> {
  late int _amountKurus = widget.item.amountKurus;
  late int _dayOfMonth = widget.item.dayOfMonth;

  /// Null = keep the current payer (or me, if they left).
  String? _payerId;
  bool _saving = false;
  String? _error;

  RecurringExpense get _item => widget.item;
  GroupDetails get _group => widget.group;

  Future<void> _save(String myId) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(recurringExpensesProvider.notifier)
          .edit(
            _item.copyWith(
              amountKurus: _amountKurus,
              dayOfMonth: _dayOfMonth,
              payerId: payerOrMe(_group, _payerId ?? _item.payerId, myId),
            ),
          );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = groupErrorMessage(error);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _stop() async {
    final confirmed = await showConfirmDialog(
      context,
      title: context.l10n.recurringStopQuestion(_item.title),
      message: context.l10n.recurringStopInfo,
      action: context.l10n.recurringStop,
      danger: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(recurringExpensesProvider.notifier).stop(_item.id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = groupErrorMessage(error);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final myId = ref.watch(authProvider)?.id;
    final isOwner = _group.isOwnedBy(myId);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(myId),
          const SizedBox(height: AppSpacing.sectionGap),
          if (isOwner && myId != null)
            ..._buildEditor(myId)
          else
            Text(RecurringDetailSheet.readOnlyHint, style: AppTextStyles.small),
        ],
      ),
    );
  }

  /// Icon, title, "Her ayın 1'i · Test evi", amount, then who pays and my
  /// share of it.
  Widget _buildHeader(String? myId) {
    final count = _group.currentMembers.length;
    final split = equalSplit(_item.amountKurus, count);
    final mine = _item.payerId == myId ? split.payer : split.each;
    final payer = payerLabel(_group, _item.payerId, myId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconTile.icon(_item.category.icon, colors: _item.category.colors),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_item.title, style: AppTextStyles.sectionTitle),
                  Text(
                    context.l10n.recurringDayGroup(
                      dayOfMonthLabel(_item.dayOfMonth),
                      _group.group.name,
                    ),
                    style: AppTextStyles.small,
                  ),
                ],
              ),
            ),
            Text(
              formatKurus(_item.amountKurus),
              style: AppTextStyles.amountSmall,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          payer == null
              ? context.l10n.recurringPayerLeft(payerLeftLabel)
              : context.l10n.recurringSplit(payer, count, formatKurus(mine)),
          style: AppTextStyles.small.copyWith(
            color: payer == null ? AppColors.warningText : null,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildEditor(String myId) {
    final payerId = payerOrMe(_group, _payerId ?? _item.payerId, myId);
    return [
      AmountInputCard(
        initialKurus: _item.amountKurus,
        onChanged: (kurus) => setState(() => _amountKurus = kurus),
      ),
      const SizedBox(height: AppSpacing.sectionGap),
      DayOfMonthPicker(
        value: _dayOfMonth,
        onChanged: (day) => setState(() => _dayOfMonth = day),
      ),
      const SizedBox(height: AppSpacing.sectionGap),
      PayerPicker(
        group: _group,
        myId: myId,
        selectedId: payerId,
        onSelected: (id) => setState(() => _payerId = id),
      ),
      const SizedBox(height: AppSpacing.sectionGap),
      SaveButton(
        onPressed: _amountKurus > 0 ? () => _save(myId) : null,
        saving: _saving,
        errorText: _error,
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _saving ? null : _stop,
        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
        child: Text(context.l10n.recurringStop),
      ),
    ];
  }
}
