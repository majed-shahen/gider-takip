import 'package:flutter/material.dart';

import '../errors/error_messages.dart';

/// A [Switch] whose new value is saved before it flips.
///
/// [onSave] writes the new value and returns whether it was saved. While it
/// runs the switch is disabled; if it fails the switch stays where it was
/// and a SnackBar says so. [value] comes from the saved state, so the
/// switch never shows something that isn't stored.
class SavedSwitch extends StatefulWidget {
  const SavedSwitch({
    super.key,
    required this.value,
    required this.onSave,
    this.enabled = true,
  });

  final bool value;

  /// True: saved. False: couldn't be saved (the SnackBar says so). Null:
  /// cancelled on purpose (e.g. a permission was declined); the caller has
  /// already told the user why, so nothing more is shown.
  final Future<bool?> Function(bool value) onSave;

  /// False while the saved value is still loading.
  final bool enabled;

  @override
  State<SavedSwitch> createState() => _SavedSwitchState();
}

class _SavedSwitchState extends State<SavedSwitch> {
  bool _saving = false;

  Future<void> _toggle(bool value) async {
    setState(() => _saving = true);
    final saved = await widget.onSave(value);
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved == false) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(saveErrorMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: widget.value,
      onChanged: widget.enabled && !_saving ? _toggle : null,
    );
  }
}
