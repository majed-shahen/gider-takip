import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// A timer-style number picker: ▲, a big number, ▼ (task 40, Hatırlatma
/// ayarları). A tap steps once; holding a button keeps stepping until it's
/// released. Without [wrap] the buttons stop at [min] / [max]; with it the
/// value goes round (23 → 0 for hours).
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
    this.wrap = false,
    this.pad = false,
    this.style,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final bool wrap;

  /// Two digits ("09"), for times.
  final bool pad;

  /// Defaults to [AppTextStyles.amountLarge].
  final TextStyle? style;
  final ValueChanged<int> onChanged;

  /// The ▲ / ▼ icons (tests find them by these).
  static const upIcon = Icons.keyboard_arrow_up_rounded;
  static const downIcon = Icons.keyboard_arrow_down_rounded;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  /// Repeats while a button is held.
  Timer? _repeat;

  static const _repeatEvery = Duration(milliseconds: 90);

  /// The next value one step [up] or down, or null at an end (no wrap).
  int? _next(bool up) {
    final w = widget;
    final v = w.value + (up ? w.step : -w.step);
    if (v > w.max) return w.wrap ? w.min : null;
    if (v < w.min) return w.wrap ? w.max : null;
    return v;
  }

  /// Reads widget.value, which the parent has updated since the last step.
  void _step(bool up) {
    final v = _next(up);
    if (v == null) {
      _stop();
      return;
    }
    widget.onChanged(v);
  }

  void _start(bool up) {
    _stop();
    _repeat = Timer.periodic(_repeatEvery, (_) => _step(up));
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  Widget _button(bool up) {
    final enabled = _next(up) != null;
    return GestureDetector(
      onTap: enabled ? () => _step(up) : null,
      onLongPressStart: enabled ? (_) => _start(up) : null,
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Container(
        width: AppSpacing.minTouch,
        height: AppSpacing.minTouch - 8,
        decoration: BoxDecoration(
          color: enabled ? AppColors.primarySoft : AppColors.segmentTrack,
          borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
        ),
        child: Icon(
          up ? NumberStepper.upIcon : NumberStepper.downIcon,
          color: enabled ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.pad
        ? widget.value.toString().padLeft(2, '0')
        : '${widget.value}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(true),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            text,
            // Same-width digits, so the number doesn't jump while it steps.
            style: (widget.style ?? AppTextStyles.amountLarge).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        _button(false),
      ],
    );
  }
}
