import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// A form label (e.g. "Kategori") with its control below.
class LabeledSection extends StatelessWidget {
  const LabeledSection({
    super.key,
    required this.label,
    required this.child,
    this.gap = 10,
  });

  final String label;
  final Widget child;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.fieldLabel),
        SizedBox(height: gap),
        child,
      ],
    );
  }
}
