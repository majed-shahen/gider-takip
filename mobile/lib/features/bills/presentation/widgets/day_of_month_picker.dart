import 'package:flutter/material.dart';

import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/labeled_section.dart';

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
      label: 'Her ayın kaçında?',
      gap: 6,
      child: DropdownButtonFormField<int>(
        initialValue: value,
        items: [
          for (var day = 1; day <= 31; day++)
            DropdownMenuItem(value: day, child: Text(trNumberSuffix(day))),
        ],
        onChanged: (day) => onChanged(day ?? 1),
      ),
    );
  }
}
