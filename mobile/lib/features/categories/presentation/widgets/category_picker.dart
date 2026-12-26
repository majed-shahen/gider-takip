import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../providers/categories_providers.dart';
import 'category_form_sheet.dart';
import '../../../../core/l10n/l10n.dart';

/// A category chip list: [choices] (built-ins), then my custom categories,
/// then "+ Yeni", which creates a category and selects it (task 39).
///
/// [selected] is shown even when it isn't in the list (e.g. an edited
/// expense under Fatura). The parent decides what a tap does, so a list
/// can let the selected chip clear itself.
class CategoryPicker extends ConsumerWidget {
  const CategoryPicker({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  final List<ExpenseCategory> choices;
  final ExpenseCategory? selected;
  final ValueChanged<ExpenseCategory> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom = ref.watch(loadedCustomCategoriesProvider);
    final current = selected;
    final all = [
      if (current != null &&
          !choices.contains(current) &&
          !custom.contains(current))
        current,
      ...choices,
      ...custom.where((c) => !choices.contains(c)),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final category in all)
          CategoryChip(
            label: category.label,
            selected: category == selected,
            onTap: () => onSelected(category),
          ),
        CategoryChip.add(
          label: context.l10n.categoryNewShort,
          onTap: () async {
            final created = await showCategoryFormSheet(context);
            if (created != null) onSelected(created);
          },
        ),
      ],
    );
  }
}
