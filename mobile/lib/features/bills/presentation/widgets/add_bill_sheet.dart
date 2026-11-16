import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/expense.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/segmented_toggle.dart';
import '../../data/bill.dart';
import '../../providers/bills_providers.dart';

/// "+" on Faturalar: add a bill or a recurring monthly expense.
Future<void> showAddBillSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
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
  ExpenseOwner _owner = ExpenseOwner.me;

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

  void _save() {
    // Temporary local ids; Supabase will assign real ids.
    final id = DateTime.now().microsecondsSinceEpoch;
    switch (_kind) {
      case _Kind.bill:
        ref
            .read(billsProvider.notifier)
            .add(
              Bill(
                id: 'bill-local-$id',
                type: _type!,
                amountKurus: _amountKurus,
                dueDate: _dueDate,
                owner: _owner,
              ),
            );
      case _Kind.recurring:
        ref
            .read(recurringExpensesProvider.notifier)
            .add(
              RecurringExpense(
                id: 'recurring-local-$id',
                title: _titleController.text.trim(),
                amountKurus: _amountKurus,
                dayOfMonth: _dayOfMonth,
                category: _category,
                owner: _owner,
              ),
            );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Move above the keyboard.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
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
            LabeledSection(
              label: 'Kime ait?',
              child: SegmentedToggle<ExpenseOwner>(
                options: const [
                  (ExpenseOwner.me, 'Sadece bana'),
                  (ExpenseOwner.shared, 'Ortak ev'),
                ],
                selected: _owner,
                onChanged: (owner) => setState(() => _owner = owner),
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            FilledButton(
              onPressed: _canSave ? _save : null,
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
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
