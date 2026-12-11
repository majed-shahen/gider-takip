import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/models/expense.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/owner_toggle.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../../core/widgets/segmented_toggle.dart';
import '../../../groups/data/group.dart';
import '../../../groups/presentation/widgets/group_picker.dart';
import '../../../groups/providers/groups_providers.dart';
import '../../data/bill.dart';
import '../../providers/bills_providers.dart';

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

  /// "Kime ait?" for a bill. Recurring items stay personal for now.
  ExpenseOwner _owner = ExpenseOwner.me;
  String? _groupId;

  /// Shared recurring items (group rent) come later.
  static const _recurringSharedHint = 'Ortak tekrarlanan giderler yakında.';

  /// My groups, or none while they load / after an error. (Read here; the
  /// build watches myGroupsProvider.)
  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  /// The group of a shared bill; null for a personal one, or while none is
  /// picked among several groups.
  GroupDetails? get _group =>
      _kind == _Kind.bill && _owner == ExpenseOwner.shared
      ? chosenGroup(_groups, _groupId)
      : null;

  bool get _isShared =>
      _kind == _Kind.bill &&
      _owner == ExpenseOwner.shared &&
      _groups.isNotEmpty;

  // Fatura
  BillType? _type;
  DateTime _dueDate = _today();
  late final _dueDateController = TextEditingController(
    text: formatTrDate(_dueDate),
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
      _dueDateController.text = formatTrDate(picked);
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
                  owner: ExpenseOwner.me,
                ),
              );
      }
    } catch (error) {
      // Logged by the repository; the sheet stays so nothing is lost.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = saveErrorMessageFor(error);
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
          Text('Yeni ekle', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 16),
          SegmentedToggle<_Kind>(
            options: const [
              (_Kind.bill, 'Fatura'),
              (_Kind.recurring, 'Her ay tekrarlanan'),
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
              label: 'Başlık',
              gap: 6,
              child: TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Ev kirası'),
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
              label: 'Son ödeme tarihi',
              gap: 6,
              child: TextField(
                controller: _dueDateController,
                readOnly: true,
                onTap: _pickDueDate,
              ),
            )
          else ...[
            _buildDayPicker(),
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
    final groups = _groups;
    final group = _group;
    final forBill = _kind == _Kind.bill;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OwnerToggle(
          label: 'Kime ait?',
          selected: _owner,
          onChanged: forBill && groups.isNotEmpty
              ? (owner) => setState(() => _owner = owner)
              : null,
          hint: !forBill
              ? _recurringSharedHint
              : groupsState.isLoading
              ? null
              : groupsState.hasError
              ? 'Gruplar yüklenemedi.'
              : OwnerToggle.noGroupHint,
        ),
        if (_isShared && groups.length > 1) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          GroupPicker(
            groups: groups,
            selected: group,
            onSelected: (id) => setState(() => _groupId = id),
          ),
        ],
        if (_isShared && group != null) ...[
          const SizedBox(height: 8),
          Text(
            '${group.group.name} · ${group.currentMembers.length} kişi · '
            'ödeyen kişi eşit böler',
            style: AppTextStyles.small,
          ),
        ],
      ],
    );
  }

  Widget _buildTypeChips() {
    return LabeledSection(
      label: 'Tür',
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

  Widget _buildDayPicker() {
    return LabeledSection(
      label: 'Her ayın kaçında?',
      gap: 6,
      child: DropdownButtonFormField<int>(
        initialValue: _dayOfMonth,
        items: [
          for (var day = 1; day <= 31; day++)
            DropdownMenuItem(value: day, child: Text(trNumberSuffix(day))),
        ],
        onChanged: (day) => setState(() => _dayOfMonth = day ?? 1),
      ),
    );
  }

  Widget _buildCategoryChips() {
    return LabeledSection(
      label: 'Kategori',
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
