import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../categories/presentation/widgets/category_form_sheet.dart';
import '../../../categories/providers/categories_providers.dart';
import '../../data/budget_limit.dart';
import '../../data/budget_repository.dart';
import '../../providers/budget_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Max length of a limit's name (the budgets.name check, 0020).
const limitNameMaxLength = 40;

/// Add a new limit, or edit / delete [existing]. "Aç" on a category that is
/// already in another limit closes this sheet and opens that one.
Future<void> showLimitSheet(
  BuildContext context, {
  BudgetLimit? existing,
}) async {
  var current = existing;
  while (true) {
    final open = await showAppBottomSheet<BudgetLimit>(
      context: context,
      builder: (_) => _LimitSheet(existing: current),
    );
    if (open == null || !context.mounted) return;
    current = open;
  }
}

class _LimitSheet extends ConsumerStatefulWidget {
  const _LimitSheet({required this.existing});

  final BudgetLimit? existing;

  @override
  ConsumerState<_LimitSheet> createState() => _LimitSheetState();
}

class _LimitSheetState extends ConsumerState<_LimitSheet> {
  late final Set<ExpenseCategory> _selected = {...?widget.existing?.categories};
  late final _name = TextEditingController(text: widget.existing?.name);
  late int _limitKurus = widget.existing?.limitKurus ?? 0;

  /// The category in another limit whose hint is shown (its chip was
  /// tapped).
  ExpenseCategory? _takenTapped;

  /// A save or delete is running.
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.existing != null;
  bool get _canSave => _selected.isNotEmpty && _limitKurus > 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() {
    final name = _name.text.trim();
    return _run(
      (limits) => limits.save(
        BudgetLimit(
          id: widget.existing?.id ?? '',
          name: name.isEmpty ? null : name,
          categories: sortCategories(_selected),
          limitKurus: _limitKurus,
        ),
      ),
    );
  }

  Future<void> _delete() => _run((limits) => limits.remove(widget.existing!));

  /// Writes to the database; the sheet closes only once it's saved. On
  /// failure the error is shown above "Kaydet" and the sheet stays.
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
        _error = budgetSaveErrorFor(error);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _toggle(ExpenseCategory c) => setState(
    () => _selected.contains(c) ? _selected.remove(c) : _selected.add(c),
  );

  /// "+ Yeni": create a category and add it to this limit.
  Future<void> _createCategory() async {
    final created = await showCategoryFormSheet(context);
    if (created != null && mounted) setState(() => _selected.add(created));
  }

  @override
  Widget build(BuildContext context) {
    final custom = ref.watch(loadedCustomCategoriesProvider);
    // The other limits: their categories can't be chosen here.
    final others = [
      for (final l in ref.watch(loadedBudgetLimitsProvider))
        if (l.id != widget.existing?.id) l,
    ];
    BudgetLimit? otherLimitOf(ExpenseCategory c) {
      for (final l in others) {
        if (l.contains(c)) return l;
      }
      return null;
    }

    final all = [
      ...ExpenseCategory.builtIns,
      ...custom,
      // A selected category that isn't listed (not expected).
      ..._selected.where(
        (c) => !ExpenseCategory.builtIns.contains(c) && !custom.contains(c),
      ),
    ];
    final taken = {for (final c in all) c: otherLimitOf(c)}
      ..removeWhere((_, l) => l == null);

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
                ? context.l10n.budgetLimitTitle(widget.existing!.displayName)
                : context.l10n.budgetNewLimit,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: context.l10n.profileCategories,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in all)
                  CategoryChip(
                    label: c.label,
                    selected: _selected.contains(c),
                    // In another limit: looks disabled; a tap explains why.
                    dimmed: taken.containsKey(c),
                    onTap: taken.containsKey(c)
                        ? () => setState(() => _takenTapped = c)
                        : () => _toggle(c),
                  ),
                CategoryChip.add(
                  label: context.l10n.categoryNewShort,
                  onTap: _createCategory,
                ),
              ],
            ),
          ),
          if (taken[_takenTapped] case final other?)
            _TakenHint(
              category: _takenTapped!,
              other: other,
              onOpen: _busy ? null : () => Navigator.of(context).pop(other),
            ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: context.l10n.budgetNameOptional,
            gap: 6,
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                LengthLimitingTextInputFormatter(limitNameMaxLength),
              ],
              decoration: InputDecoration(
                hintText: _selected.isEmpty
                    ? context.l10n.budgetNameHint
                    : autoLimitName(sortCategories(_selected)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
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
              child: Text(context.l10n.budgetDeleteLimit),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Market zaten 'Market + Yeme-İçme' limitinde" + "Aç" (opens that limit).
class _TakenHint extends StatelessWidget {
  const _TakenHint({
    required this.category,
    required this.other,
    required this.onOpen,
  });

  final ExpenseCategory category;
  final BudgetLimit other;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            context.l10n.budgetCategoryInOther(
              category.label,
              other.displayName,
            ),
            style: AppTextStyles.small,
          ),
        ),
        TextButton(
          onPressed: onOpen,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            textStyle: AppTextStyles.small.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(context.l10n.budgetEnable),
        ),
      ],
    );
  }
}
