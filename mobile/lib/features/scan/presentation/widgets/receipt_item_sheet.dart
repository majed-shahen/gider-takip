import 'package:flutter/material.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/save_button.dart';
import '../../data/scanned_receipt.dart';
import '../../../categories/presentation/widgets/category_picker.dart';
import '../../../../core/l10n/l10n.dart';

/// What the item sheet returns (null: closed without a change).
sealed class ItemSheetResult {
  const ItemSheetResult();
}

class ItemSaved extends ItemSheetResult {
  const ItemSaved(this.item);

  final ScannedItem item;
}

class ItemDeleted extends ItemSheetResult {
  const ItemDeleted();
}

/// Edit an item ([item] given) or add one (null) on Tarama Sonucu.
Future<ItemSheetResult?> showReceiptItemSheet(
  BuildContext context, {
  ScannedItem? item,
}) {
  return showAppBottomSheet<ItemSheetResult>(
    context: context,
    builder: (_) => ReceiptItemSheet(item: item),
  );
}

class ReceiptItemSheet extends StatefulWidget {
  const ReceiptItemSheet({super.key, this.item});

  final ScannedItem? item;

  @override
  State<ReceiptItemSheet> createState() => _ReceiptItemSheetState();
}

class _ReceiptItemSheetState extends State<ReceiptItemSheet> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late int _amountKurus = widget.item?.totalKurus ?? 0;
  late ExpenseCategory _category =
      widget.item?.category ?? ExpenseCategory.market;

  bool get _canSave => _name.text.trim().isNotEmpty && _amountKurus > 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final item = widget.item;
    Navigator.of(context).pop(
      ItemSaved(
        // copyWith keeps the printed name and quantity, and clears the
        // warning: the user has checked this line.
        item == null
            ? ScannedItem(
                name: name,
                totalKurus: _amountKurus,
                category: _category,
              )
            : item.copyWith(
                name: name,
                totalKurus: _amountKurus,
                category: _category,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawName = widget.item?.rawName;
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
          Text(
            widget.item == null
                ? context.l10n.receiptAddItem
                : context.l10n.receiptEditItem,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 16),
          LabeledSection(
            label: context.l10n.receiptItemName,
            gap: 6,
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: context.l10n.receiptItemNameHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (rawName != null && rawName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              context.l10n.receiptOnPaper(rawName),
              style: AppTextStyles.small,
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          AmountInputCard(
            initialKurus: _amountKurus,
            onChanged: (kurus) => setState(() => _amountKurus = kurus),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: context.l10n.commonCategory,
            child: CategoryPicker(
              choices: ExpenseCategory.builtIns,
              selected: _category,
              onSelected: (category) => setState(() => _category = category),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(onPressed: _canSave ? _save : null, saving: false),
          if (widget.item != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(const ItemDeleted()),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.dangerText,
              ),
              child: Text(context.l10n.receiptDeleteItem),
            ),
          ],
        ],
      ),
    );
  }
}
