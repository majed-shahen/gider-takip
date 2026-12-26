import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/category_style.dart';
import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../../../core/widgets/save_button.dart';
import '../../data/category_repository.dart';
import '../../providers/categories_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Max length of a custom category name (save_category checks the same).
const categoryNameMaxLength = 24;

/// Create a custom category, or edit [existing]. Returns the saved category
/// (null when closed without saving).
Future<ExpenseCategory?> showCategoryFormSheet(
  BuildContext context, {
  ExpenseCategory? existing,
}) {
  return showAppBottomSheet<ExpenseCategory>(
    context: context,
    builder: (_) => _CategoryFormSheet(existing: existing),
  );
}

/// "Bir ad yaz." / "En fazla 24 karakter." or null when valid.
String? validateCategoryName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return currentL10n.categoryNameRequired;
  if (name.length > categoryNameMaxLength) {
    return currentL10n.categoryNameTooLong(categoryNameMaxLength);
  }
  return null;
}

class _CategoryFormSheet extends ConsumerStatefulWidget {
  const _CategoryFormSheet({required this.existing});

  final ExpenseCategory? existing;

  @override
  ConsumerState<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<_CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.label);
  late String _icon = widget.existing?.iconName ?? defaultCategoryIcon;
  late String _color = widget.existing?.colorName ?? defaultCategoryColor;
  bool _saving = false;
  String? _error;

  static const double _swatchSize = 36;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Saves through save_category(); the sheet closes only once it's saved.
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(customCategoriesProvider.notifier)
          .save(
            existing: widget.existing,
            name: _name.text.trim(),
            iconName: _icon,
            colorName: _color,
          );
      if (mounted) Navigator.of(context).pop(saved);
    } catch (error) {
      // Logged by the repository.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = categorySaveErrorFor(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = categoryColorFor(_color);

    // Keyboard and navigation bar space: showAppBottomSheet.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null
                  ? context.l10n.categoryNewTitle
                  : context.l10n.categoryEditTitle,
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            LabeledTextField(
              label: context.l10n.commonName,
              hint: context.l10n.categoryNameHint,
              controller: _name,
              validator: validateCategoryName,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            LabeledSection(
              label: context.l10n.categoryIcon,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final MapEntry(key: name, value: icon)
                      in categoryIcons.entries)
                    _Selectable(
                      selected: name == _icon,
                      semanticLabel: name,
                      onTap: () => setState(() => _icon = name),
                      child: IconTile.icon(icon, colors: colors),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            LabeledSection(
              label: context.l10n.categoryColor,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final MapEntry(key: name, value: pair)
                      in categoryColors.entries)
                    _Selectable(
                      selected: name == _color,
                      semanticLabel: name,
                      circle: true,
                      onTap: () => setState(() => _color = name),
                      child: Container(
                        width: _swatchSize,
                        height: _swatchSize,
                        decoration: BoxDecoration(
                          color: pair.background,
                          shape: BoxShape.circle,
                          border: Border.all(color: pair.text, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            SaveButton(onPressed: _save, saving: _saving, errorText: _error),
          ],
        ),
      ),
    );
  }
}

/// An icon or color choice: a green ring when selected.
class _Selectable extends StatelessWidget {
  const _Selectable({
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.circle = false,
  });

  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final shape = circle
        ? const CircleBorder()
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius + 3),
          );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        shape: shape.copyWith(
          side: BorderSide(
            color: selected ? AppColors.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(3), child: child),
        ),
      ),
    );
  }
}
