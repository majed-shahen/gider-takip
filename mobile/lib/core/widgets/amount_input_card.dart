import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/amount_entry.dart';
import '../utils/money_format.dart';
import '../l10n/l10n.dart';

/// Big centered "Tutar" field in the Turkish bank-transfer style, with a
/// lira zone and a kuruş zone: "₺50,25". Reports the amount in kuruş.
///
/// * Digits build the lira part (5 → ₺5,00, 5000 → ₺5.000,00); ",00" stays.
/// * Tapping ",00" or pressing the comma/dot key moves to the kuruş zone
///   (",2" + grey "0" = 20 kuruş, then ",25"). Tapping the lira part goes
///   back. Backspace deletes in the active zone; with no kuruş left it moves
///   back to the lira zone.
/// * Active: primary 2px border, the active zone in primary with a blinking
///   caret. Untouched parts are grey. No text selection anywhere.
///
/// The rules live in [AmountEntry] (pure, unit-tested); this widget only
/// shows the entry and feeds it keystrokes.
class AmountInputCard extends StatefulWidget {
  const AmountInputCard({
    super.key,
    required this.onChanged,
    this.initialKurus = 0,
  });

  final ValueChanged<int> onChanged;

  /// Starting value, e.g. an existing limit being edited. Read once, like a
  /// TextField's initial text: later changes don't reset what was typed.
  final int initialKurus;

  @override
  State<AmountInputCard> createState() => _AmountInputCardState();
}

class _AmountInputCardState extends State<AmountInputCard> {
  /// The hidden field always holds this one invisible character, so that
  /// Backspace also reaches us when the amount is "empty" (Android keyboards
  /// send nothing for Backspace in an empty field).
  static const _sentinel = '​';

  late AmountEntry _entry = AmountEntry.fromKurus(widget.initialKurus);
  final _focusNode = FocusNode();
  final _keys = TextEditingController.fromValue(_sentinelValue);

  static const _sentinelValue = TextEditingValue(
    text: _sentinel,
    selection: TextSelection.collapsed(offset: 1),
  );

  @override
  void initState() {
    super.initState();
    // Rebuild for the border, the highlight and the caret.
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _keys.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Turns what the keyboard typed into [AmountEntry] steps, then puts the
  /// hidden field back to just the sentinel.
  void _onKeys(String text) {
    var entry = _entry;
    if (text.isEmpty) {
      entry = entry.backspace(); // Backspace deleted the sentinel
    } else {
      for (final char in text.replaceAll(_sentinel, '').split('')) {
        final digit = int.tryParse(char);
        if (digit != null) {
          entry = entry.typeDigit(digit);
        } else if (char == ',' || char == '.') {
          // Both marks, whatever the language: the keyboard decides which
          // one it shows. Thousands are never typed (they are added).
          entry = entry.typeSeparator();
        }
      }
    }
    _keys.value = _sentinelValue;
    _update(entry);
  }

  void _update(AmountEntry entry) {
    final changed = entry.kurus != _entry.kurus;
    setState(() => _entry = entry);
    if (changed) widget.onChanged(entry.kurus);
  }

  /// Any tap: focus and show the keyboard (also when it is already focused
  /// but the keyboard was closed with Back). [zone]: the part that was tapped.
  void _activate([AmountZone? zone]) {
    if (zone != null) _update(_entry.select(zone));
    if (_focusNode.hasFocus) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      _focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focusNode.hasFocus;
    final radius = BorderRadius.circular(AppSpacing.cardRadiusLarge);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: focused
            ? const BorderSide(color: AppColors.primary, width: 2)
            : const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _activate,
        customBorder: RoundedRectangleBorder(borderRadius: radius),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Text(
                context.l10n.commonAmount,
                style: AppTextStyles.labelRegular,
              ),
              const SizedBox(height: 4),
              Semantics(
                container: true,
                label: context.l10n.commonAmount,
                value: formatKurus(_entry.kurus),
                textField: true,
                focused: focused,
                child: ExcludeSemantics(
                  child: _AmountDisplay(
                    entry: _entry,
                    focused: focused,
                    onTapZone: _activate,
                  ),
                ),
              ),
              _HiddenKeyboardField(
                controller: _keys,
                focusNode: _focusNode,
                onChanged: _onKeys,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "₺ 50 , 25": each zone is its own tappable part; the caret sits at the end
/// of the active zone.
class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({
    required this.entry,
    required this.focused,
    required this.onTapZone,
  });

  final AmountEntry entry;
  final bool focused;
  final ValueChanged<AmountZone> onTapZone;

  @override
  Widget build(BuildContext context) {
    final base = AppTextStyles.amountInput;
    TextStyle colored(Color color) => base.copyWith(color: color);

    final liraActive = focused && entry.zone == AmountZone.lira;
    final kurusActive = focused && entry.zone == AmountZone.kurus;
    final liraEmpty = entry.lira == 0;
    final kurusEmpty = entry.kurusDigits.isEmpty;

    final grey = colored(AppColors.textSecondary);
    final liraStyle = liraEmpty
        ? grey
        : colored(liraActive ? AppColors.primary : AppColors.textPrimary);
    final kurusStyle = colored(
      kurusActive ? AppColors.primary : AppColors.textPrimary,
    );
    // ",00" is grey until a kuruş digit is typed.
    final commaStyle = kurusEmpty ? grey : colored(AppColors.textPrimary);

    // Big amounts shrink instead of overflowing the card.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => onTapZone(AmountZone.lira),
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '₺',
                  style: liraEmpty && kurusEmpty
                      ? grey
                      : colored(AppColors.textPrimary),
                ),
                Text(
                  entry.liraText,
                  key: const Key('amount-lira'),
                  style: liraStyle,
                ),
                _Caret(visible: liraActive, height: base.fontSize!),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => onTapZone(AmountZone.kurus),
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(decimalSeparator, style: commaStyle),
                if (!kurusEmpty)
                  Text(
                    entry.kurusDigits,
                    key: const Key('amount-kurus'),
                    style: kurusStyle,
                  ),
                _Caret(visible: kurusActive, height: base.fontSize!),
                if (entry.kurusPlaceholders > 0)
                  Text(
                    '0' * entry.kurusPlaceholders,
                    key: const Key('amount-kurus-placeholder'),
                    style: grey,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 2px caret that blinks while [visible]. Always takes its width, so the
/// amount doesn't move when the caret jumps between zones.
class _Caret extends StatefulWidget {
  const _Caret({required this.visible, required this.height});

  final bool visible;
  final double height;

  /// Flutter's own text cursor blinks at this rate.
  static const halfPeriod = Duration(milliseconds: 500);

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> {
  Timer? _timer;
  bool _on = true;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Caret old) {
    super.didUpdateWidget(old);
    if (old.visible != widget.visible) _sync();
  }

  /// Starts blinking (caret first shown) when visible, stops otherwise.
  void _sync() {
    _timer?.cancel();
    _timer = null;
    _on = true;
    if (widget.visible) {
      _timer = Timer.periodic(
        _Caret.halfPeriod,
        (_) => setState(() => _on = !_on),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: widget.visible ? const Key('amount-caret') : null,
      width: 2,
      height: widget.height,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      color: widget.visible && _on ? AppColors.primary : Colors.transparent,
    );
  }
}

/// Receives the keystrokes. Invisible and 1px: what the user sees is
/// [_AmountDisplay]. Numeric keyboard with a comma/dot key.
class _HiddenKeyboardField extends StatelessWidget {
  const _HiddenKeyboardField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1,
      height: 1,
      child: Opacity(
        opacity: 0,
        child: IgnorePointer(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autocorrect: false,
            enableSuggestions: false,
            enableInteractiveSelection: false,
            showCursor: false,
            maxLines: 1,
            decoration: const InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}
