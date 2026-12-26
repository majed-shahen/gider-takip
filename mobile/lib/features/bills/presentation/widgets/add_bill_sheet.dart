import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/expense.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/owner_toggle.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../../core/widgets/segmented_toggle.dart';
import '../../../groups/data/group.dart';
import '../../../groups/data/groups_repository.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../groups/presentation/widgets/group_picker.dart';
import '../../../groups/presentation/widgets/payer_picker.dart';
import '../../../groups/providers/groups_providers.dart';
import '../../data/bill.dart';
import '../../providers/bills_providers.dart';
import 'day_of_month_picker.dart';
import '../../../../core/l10n/l10n.dart';

/// "+" on Faturalar: add a bill or a recurring monthly expense.
Future<void> showAddBillSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) => const AddBillSheet(),
  );
}

enum _Kind { bill, recurring }

class AddBillSheet extends ConsumerStatefulWidget {
  const AddBillSheet({super.key});

  @override
  ConsumerState<AddBillSheet> createState() => _AddBillSheetState();
}

class _AddBillSheetState extends ConsumerState<AddBillSheet> {
  static const _recurringCategories = [
    ExpenseCategory.kira,
    ExpenseCategory.fatura,
    ...ExpenseCategory.manualEntryChoices,
  ];

  _Kind _kind = _Kind.bill;
  int _amountKurus = 0;
  bool _saving = false;
  String? _error;

  /// "Kime ait?"
  ExpenseOwner _owner = ExpenseOwner.me;
  String? _groupId;

  /// "Kim ödüyor?" for a shared recurring item; null = me (the default).
  String? _payerId;

  /// A shared recurring item can only be created by the group owner (0012).
  static String get _ownerOnlyHint => currentL10n.billOnlyOwnerRecurring;

  String? get _myId => ref.read(authProvider)?.id;

  /// My groups, or none while they load / after an error. (Read here; the
  /// build watches myGroupsProvider.)
  List<GroupDetails> get _allGroups =>
      ref.read(myGroupsProvider).value ?? const [];

  /// The groups this item may go to: any of mine for a bill, only those I
  /// own (Kurucu) for a recurring item.
  List<GroupDetails> get _groups => _kind == _Kind.bill
      ? _allGroups
      : [
          for (final g in _allGroups)
            if (g.isOwnedBy(_myId)) g,
        ];

  bool get _isShared => _owner == ExpenseOwner.shared && _groups.isNotEmpty;

  /// The group of a shared item; null for a personal one, or while none is
  /// picked among several groups.
  GroupDetails? get _group => _isShared ? chosenGroup(_groups, _groupId) : null;

  // Fatura
  BillType? _type;
  DateTime _dueDate = _today();
  late final _dueDateController = TextEditingController(
    text: formatDate(_dueDate),
  );

  // Her ay tekrarlanan
  final _titleController = TextEditingController();
  int _dayOfMonth = 1;
  ExpenseCategory _category = ExpenseCategory.kira;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _canSave =>
      _amountKurus > 0 &&
      (!_isShared || _group != null) &&
      switch (_kind) {
        _Kind.bill => _type != null,
        _Kind.recurring => _titleController.text.trim().isNotEmpty,
      };

  @override
  void dispose() {
    _dueDateController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final today = _today();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(today.year - 1, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = picked;
      _dueDateController.text = formatDate(picked);
    });
  }

  /// Saves to Supabase; the sheet closes only once it's saved. Ids come from
  /// the database. A shared bill belongs to its group: every member sees it
  /// and whoever pays it splits it equally.
  Future<void> _save() async {
    if (_saving) return;
    final group = _isShared ? _group : null;
    setState(() => _saving = true);
    try {
      switch (_kind) {
        case _Kind.bill:
          await ref
              .read(billsProvider.notifier)
              .add(
                Bill(
                  id: '',
                  type: _type!,
                  amountKurus: _amountKurus,
                  dueDate: _dueDate,
                  owner: group == null ? ExpenseOwner.me : ExpenseOwner.shared,
                  groupId: group?.group.id,
                ),
              );
        case _Kind.recurring:
          await ref
              .read(recurringExpensesProvider.notifier)
              .add(
                RecurringExpense(
                  id: '',
                  title: _titleController.text.trim(),
                  amountKurus: _amountKurus,
                  dayOfMonth: _dayOfMonth,
                  category: _category,
                  owner: group == null ? ExpenseOwner.me : ExpenseOwner.shared,
                  groupId: group?.group.id,
                  payerId: group == null
                      ? null
                      : payerOrMe(group, _payerId, _myId!),
                ),
              );
      }
    } catch (error) {
      // Logged by the repository; the sheet stays so nothing is lost.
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
    // Keyboard and navigation bar space: showAppBottomSheet.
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
          Text(context.l10n.billAddNew, style: AppTextStyles.sectionTitle),
          SizedBox(height: 16),
          SegmentedToggle<_Kind>(
            options: [
              (_Kind.bill, context.l10n.entryBill),
              (_Kind.recurring, context.l10n.billRecurringExpense),
            ],
            selected: _kind,
            onChanged: (kind) => setState(() => _kind = kind),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          if (_kind == _Kind.bill) ...[
            _buildTypeChips(),
            const SizedBox(height: AppSpacing.sectionGap),
          ] else ...[
            LabeledSection(
              label: context.l10n.expenseTitleLabel,
              gap: 6,
              child: TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: context.l10n.billTitleHint,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          AmountInputCard(
            onChanged: (kurus) => setState(() => _amountKurus = kurus),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          if (_kind == _Kind.bill)
            LabeledSection(
              label: context.l10n.billDueDate,
              gap: 6,
              child: TextField(
                controller: _dueDateController,
                readOnly: true,
                onTap: _pickDueDate,
              ),
            )
          else ...[
            DayOfMonthPicker(
              value: _dayOfMonth,
              onChanged: (day) => setState(() => _dayOfMonth = day),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            _buildCategoryChips(),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          _buildOwner(),
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(
            onPressed: _canSave ? _save : null,
            saving: _saving,
            errorText: _error,
          ),
        ],
      ),
    );
  }

  Widget _buildOwner() {
    final groupsState = ref.watch(myGroupsProvider);
    final myId = ref.watch(authProvider)?.id;
    final groups = _groups;
    final group = _group;
    final forBill = _kind == _Kind.bill;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OwnerToggle(
          label: context.l10n.commonWhoseIsIt,
          // A personal item when no group is allowed (e.g. switched to
          // "Her ay tekrarlanan" without owning a group).
          selected: _isShared ? _owner : ExpenseOwner.me,
          onChanged: groups.isNotEmpty
              ? (owner) => setState(() => _owner = owner)
              : null,
          hint: groupsState.isLoading
              ? null
              : groupsState.hasError
              ? context.l10n.groupsLoadFailed
              : _allGroups.isEmpty
              ? OwnerToggle.noGroupHint
              : _ownerOnlyHint,
        ),
        if (_isShared && groups.length > 1) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          GroupPicker(
            groups: groups,
            selected: group,
            onSelected: (id) => setState(() => _groupId = id),
          ),
        ],
        if (_isShared && group != null && forBill) ...[
          const SizedBox(height: 8),
          Text(
            context.l10n.billSplitWhenPaid(
              group.group.name,
              group.currentMembers.length,
            ),
            style: AppTextStyles.small,
          ),
        ],
        if (_isShared && group != null && !forBill && myId != null) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          PayerPicker(
            group: group,
            myId: myId,
            selectedId: payerOrMe(group, _payerId, myId),
            onSelected: (id) => setState(() => _payerId = id),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.billSplitPayer(
              group.group.name,
              group.currentMembers.length,
              payerLabel(group, payerOrMe(group, _payerId, myId), myId) ?? '',
            ),
            style: AppTextStyles.small,
          ),
        ],
      ],
    );
  }

  Widget _buildTypeChips() {
    return LabeledSection(
      label: context.l10n.billType,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in BillType.values)
            CategoryChip(
              label: type.label,
              selected: type == _type,
              onTap: () => setState(() => _type = type),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryChips() {
    return LabeledSection(
      label: context.l10n.commonCategory,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final category in _recurringCategories)
            CategoryChip(
              label: category.label,
              selected: category == _category,
              onTap: () => setState(() => _category = category),
            ),
        ],
      ),
    );
  }
}
