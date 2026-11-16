import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../data/budget_limit.dart';
import '../../data/budget_progress.dart';
import '../../providers/budget_providers.dart';

/// Add a new limit, or edit / delete [existing].
Future<void> showLimitSheet(BuildContext context, {CategoryBudget? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _LimitSheet(existing: existing),
  );
}

class _LimitSheet extends ConsumerStatefulWidget {
  const _LimitSheet({required this.existing});

  final CategoryBudget? existing;

  @override
  ConsumerState<_LimitSheet> createState() => _LimitSheetState();
}

class _LimitSheetState extends ConsumerState<_LimitSheet> {
  late ExpenseCategory? _category = widget.existing?.category;
  late int _limitKurus = widget.existing?.limitKurus ?? 0;

  bool get _isEditing => widget.existing != null;
  bool get _canSave => _category != null && _limitKurus > 0;

  void _save() {
    ref
        .read(budgetLimitsProvider.notifier)
        .upsert(BudgetLimit(category: _category!, limitKurus: _limitKurus));
    Navigator.of(context).pop();
  }

  void _delete() {
    ref.read(budgetLimitsProvider.notifier).remove(widget.existing!.category);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final limited = {
      for (final l in ref.watch(budgetLimitsProvider)) l.category,
    };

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
            Text(
              _isEditing
                  ? '${widget.existing!.category.label} limiti'
                  : 'Yeni limit',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            // When editing, the category is fixed.
            if (!_isEditing) ...[
              LabeledSection(
                label: 'Kategori',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ExpenseCategory.values)
                      if (!limited.contains(c))
                        CategoryChip(
                          label: c.label,
                          selected: c == _category,
                          onTap: () => setState(() => _category = c),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
            ],
            AmountInputCard(
              initialKurus: _limitKurus,
              onChanged: (kurus) => setState(() => _limitKurus = kurus),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            FilledButton(
              onPressed: _canSave ? _save : null,
              child: const Text('Kaydet'),
            ),
            if (_isEditing) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  textStyle: AppTextStyles.bodyStrong,
                ),
                child: const Text('Limiti sil'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
