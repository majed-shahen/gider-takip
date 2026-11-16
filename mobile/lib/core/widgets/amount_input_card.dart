import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/money_format.dart';

/// Big centered "Tutar" field. Reports the amount in kuruş.
class AmountInputCard extends StatefulWidget {
  const AmountInputCard({
    super.key,
    required this.onChanged,
    this.initialKurus = 0,
  });

  final ValueChanged<int> onChanged;

  /// Starting value, e.g. an existing limit being edited.
  final int initialKurus;

  @override
  State<AmountInputCard> createState() => _AmountInputCardState();
}

class _AmountInputCardState extends State<AmountInputCard> {
  late final _controller = TextEditingController(
    text: formatKurus(widget.initialKurus),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Text('Tutar', style: AppTextStyles.labelRegular),
            const SizedBox(height: 4),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              inputFormatters: [KurusInputFormatter()],
              textAlign: TextAlign.center,
              style: AppTextStyles.amountInput,
              // Override the themed outlined input: this field has no box.
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (text) => widget.onChanged(parseKurus(text)),
            ),
          ],
        ),
      ),
    );
  }
}
