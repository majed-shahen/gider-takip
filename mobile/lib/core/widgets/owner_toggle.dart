import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/app_text_styles.dart';
import 'labeled_section.dart';
import 'segmented_toggle.dart';

/// "Sadece bana / Ortak ev" for Gider Ekle and the Yeni ekle sheet.
///
/// A shared expense needs a group (docs/database.md, decision 1). Without
/// [onChanged] (no group yet, or a form that can't save shared items yet)
/// "Ortak ev" is shown disabled and [hint] explains why.
class OwnerToggle extends StatelessWidget {
  const OwnerToggle({
    super.key,
    required this.label,
    this.selected = ExpenseOwner.me,
    this.onChanged,
    this.hint = comingSoonHint,
  });

  final String label;
  final ExpenseOwner selected;

  /// Null: "Ortak ev" can't be chosen.
  final ValueChanged<ExpenseOwner>? onChanged;

  /// Shown under the toggle while "Ortak ev" is disabled; null for none.
  final String? hint;

  /// For forms that don't save shared items yet.
  static const comingSoonHint = 'Ortak ev grupları yakında.';

  /// When the user isn't in any group.
  static const noGroupHint =
      'Ortak gider için önce Ortak Ev sekmesinden bir gruba katıl.';

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final hint = this.hint;
    return LabeledSection(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedToggle<ExpenseOwner>(
            options: const [
              (ExpenseOwner.me, 'Sadece bana'),
              (ExpenseOwner.shared, 'Ortak ev'),
            ],
            selected: enabled ? selected : ExpenseOwner.me,
            disabled: enabled ? const {} : const {ExpenseOwner.shared},
            onChanged: onChanged ?? (_) {},
          ),
          if (!enabled && hint != null) ...[
            const SizedBox(height: 6),
            Text(hint, style: AppTextStyles.small),
          ],
        ],
      ),
    );
  }
}
