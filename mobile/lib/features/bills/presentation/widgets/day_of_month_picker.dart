import 'package:flutter/material.dart';

import '../../data/recurring_logic.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/l10n/l10n.dart';

/// "Her ayın kaçında?": 1–31 (short months use their last day).
class DayOfMonthPicker extends StatelessWidget {
  const DayOfMonthPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return LabeledSection(
      label: context.l10n.dayOfMonthQuestion,
      gap: 6,
      child: DropdownButtonFormField<int>(
        initialValue: value,
        items: [
          for (var day = 1; day <= 31; day++)
            DropdownMenuItem(value: day, child: Text(dayOfMonthNumber(day))),
        ],
        onChanged: (day) => onChanged(day ?? 1),
      ),
    );
  }
}
