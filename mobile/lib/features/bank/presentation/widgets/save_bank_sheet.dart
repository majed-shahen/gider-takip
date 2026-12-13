import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/models/expense.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/owner_toggle.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../groups/data/group.dart';
import '../../../groups/presentation/widgets/group_picker.dart';
import '../../../groups/providers/groups_providers.dart';
import '../../data/bank_transaction.dart';
import '../../providers/bank_providers.dart';
import 'bank_format.dart';
import '../../../../core/widgets/large_amount_dialog.dart';

/// The categories offered for a bank purchase.
const bankCategoryChoices = [
  ExpenseCategory.market,
  ExpenseCategory.yemeIcme,
  ExpenseCategory.ulasim,
  ExpenseCategory.temizlik,
  ExpenseCategory.eglence,
  ExpenseCategory.fatura,
  ExpenseCategory.kisiselBakim,
  ExpenseCategory.diger,
];

/// Kaydet on a BankAlert card: the category (the suggestion pre-selected)
/// and Kime ait? like Gider Ekle. Returns the saved category, or null when
/// closed without saving.
Future<ExpenseCategory?> showSaveBankSheet(
  BuildContext context,
  BankTransaction tx,
) => showAppBottomSheet<ExpenseCategory>(
  context: context,
  builder: (_) => SaveBankSheet(tx: tx),
);

class SaveBankSheet extends ConsumerStatefulWidget {
  const SaveBankSheet({super.key, required this.tx});

  final BankTransaction tx;

  @override
  ConsumerState<SaveBankSheet> createState() => _SaveBankSheetState();
}

class _SaveBankSheetState extends ConsumerState<SaveBankSheet> {
  late ExpenseCategory _category =
      bankCategoryChoices.contains(widget.tx.suggestedCategory)
      ? widget.tx.suggestedCategory
      : ExpenseCategory.diger;
  ExpenseOwner _owner = ExpenseOwner.me;
  String? _groupId;
  bool _saving = false;
  String? _error;

  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  bool get _isShared => _owner == ExpenseOwner.shared && _groups.isNotEmpty;

  GroupDetails? get _group => _isShared ? chosenGroup(_groups, _groupId) : null;

  Future<void> _save() async {
    // Ortak with several groups and none picked yet.
    if (_isShared && _group == null) {
      setState(() => _error = 'Ortak harcama için bir grup seç.');
      return;
    }
    if (!await confirmLargeAmount(context, widget.tx.amountKurus) || !mounted) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(bankTransactionsProvider.notifier)
          .save(widget.tx, category: _category, groupId: _group?.group.id);
      if (mounted) Navigator.of(context).pop(_category);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = saveErrorMessageFor(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final groupsState = ref.watch(myGroupsProvider);
    final groups = _groups;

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
          Text(tx.title, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(
            '${formatKurusCompact(tx.amountKurus)} · '
            '${bankDateLabel(tx.occurredAt)} · ${tx.bank}',
            style: AppTextStyles.small,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: 'Kategori',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in bankCategoryChoices)
                  CategoryChip(
                    label: c.label,
                    selected: c == _category,
                    onTap: () => setState(() => _category = c),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          OwnerToggle(
            label: 'Bu gider kime ait?',
            selected: _isShared ? _owner : ExpenseOwner.me,
            onChanged: groups.isEmpty
                ? null
                : (owner) => setState(() => _owner = owner),
            hint: groupsState.isLoading
                ? null
                : groupsState.hasError
                ? 'Gruplar yüklenemedi.'
                : OwnerToggle.noGroupHint,
          ),
          if (_isShared && groups.length > 1) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            GroupPicker(
              groups: groups,
              selected: _group,
              onSelected: (id) => setState(() => _groupId = id),
            ),
          ],
          if (_group != null) ...[
            const SizedBox(height: 8),
            Text(
              '${_group!.group.name} · '
              '${_group!.currentMembers.length} kişi · eşit bölünür',
              style: AppTextStyles.small,
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(onPressed: _save, saving: _saving, errorText: _error),
        ],
      ),
    );
  }
}
