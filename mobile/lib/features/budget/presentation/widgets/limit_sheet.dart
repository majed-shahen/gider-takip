import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/save_button.dart';
import '../../data/budget_limit.dart';
import '../../data/budget_progress.dart';
import '../../providers/budget_providers.dart';

/// Add a new limit, or edit / delete [existing].
Future<void> showLimitSheet(BuildContext context, {CategoryBudget? existing}) {
  return showAppBottomSheet<void>(
    context: context,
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

  /// A save or delete is running.
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.existing != null;
  bool get _canSave => _category != null && _limitKurus > 0;

  Future<void> _save() => _run(
    (limits) => limits.upsert(
      BudgetLimit(category: _category!, limitKurus: _limitKurus),
    ),
  );

  Future<void> _delete() =>
      _run((limits) => limits.remove(widget.existing!.category));

  /// Writes to public.budget_limits; the sheet closes only once it's saved.
  /// On failure the error is shown above "Kaydet" and the sheet stays.
  Future<void> _run(
    Future<void> Function(BudgetLimitsNotifier limits) write,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await write(ref.read(budgetLimitsProvider.notifier));
    } catch (error) {
      // Logged by the repository.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = saveErrorMessageFor(error);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final limited = {
      for (final l in ref.watch(loadedBudgetLimitsProvider)) l.category,
    };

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
          SaveButton(
            onPressed: _canSave ? _save : null,
            saving: _busy,
            errorText: _error,
          ),
          if (_isEditing) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _delete,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                textStyle: AppTextStyles.bodyStrong,
              ),
              child: const Text('Limiti sil'),
            ),
          ],
        ],
      ),
    );
  }
}
