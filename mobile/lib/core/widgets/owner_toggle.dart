import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/app_text_styles.dart';
import 'labeled_section.dart';
import 'segmented_toggle.dart';

/// "Sadece bana / Ortak ev" for Gider Ekle and the Yeni ekle sheet.
///
/// A shared expense needs a group (docs/database.md, decision 1), and groups
/// aren't built yet, so "Ortak ev" is shown disabled with a hint and every
/// expense is saved as personal.
class OwnerToggle extends StatelessWidget {
  const OwnerToggle({super.key, required this.label});

  final String label;

  static const comingSoonHint = 'Ortak ev grupları yakında.';

  @override
  Widget build(BuildContext context) {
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
            selected: ExpenseOwner.me,
            disabled: const {ExpenseOwner.shared},
            onChanged: (_) {},
          ),
          const SizedBox(height: 6),
          Text(comingSoonHint, style: AppTextStyles.small),
        ],
      ),
    );
  }
}
