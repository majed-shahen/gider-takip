import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/amount_input_card.dart';

/// Types into the (first) AmountInputCard like a keyboard: [keys] are
/// digits, "," / "." for the kuruş zone; [backspaces] are sent first, e.g.
/// to clear a pre-filled ₺22.000 (5 lira digits) before typing a new value.
///
/// enterAmount(tester, '250') → ₺250,00; enterAmount(tester, '50,25') → ₺50,25.
Future<void> enterAmount(
  WidgetTester tester,
  String keys, {
  int backspaces = 0,
}) async {
  final field = find
      .descendant(
        of: find.byType(AmountInputCard),
        matching: find.byType(TextField),
      )
      .first;
  for (var i = 0; i < backspaces; i++) {
    await tester.enterText(field, ''); // Backspace
    await tester.pump();
  }
  for (final key in keys.split('')) {
    if (key.isEmpty) continue;
    await tester.enterText(field, key);
    await tester.pump();
  }
}
