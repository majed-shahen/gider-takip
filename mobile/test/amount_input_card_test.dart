import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/widgets/amount_input_card.dart';

import 'helpers/pump_app.dart';

void main() {
  late int lastKurus;

  Future<void> pumpCard(WidgetTester tester, {int initialKurus = 0}) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    lastKurus = initialKurus;
    await tester.pumpWidget(
      testMaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AmountInputCard(
                initialKurus: initialKurus,
                onChanged: (kurus) => lastKurus = kurus,
              ),
              // Something else to move the focus to.
              const TextField(key: Key('other')),
            ],
          ),
        ),
      ),
    );
  }

  // The hidden field that receives the keystrokes.
  Finder keysField() => find.descendant(
    of: find.byType(AmountInputCard),
    matching: find.byType(TextField),
  );

  /// Sends keys like a keyboard: digits, ",", "." and "<" for Backspace.
  Future<void> typeKeys(WidgetTester tester, String keys) async {
    for (final k in keys.split('')) {
      await tester.enterText(keysField(), k == '<' ? '' : k);
      await tester.pump();
    }
  }

  Future<void> tapCard(WidgetTester tester) async {
    await tester.tap(find.text('Tutar'));
    await tester.pump();
  }

  Text part(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key)));
  String? lira(WidgetTester tester) => part(tester, 'amount-lira').data;
  String? kurus(WidgetTester tester) =>
      find.byKey(const Key('amount-kurus')).evaluate().isEmpty
      ? ''
      : part(tester, 'amount-kurus').data;
  String? placeholder(WidgetTester tester) =>
      find.byKey(const Key('amount-kurus-placeholder')).evaluate().isEmpty
      ? ''
      : part(tester, 'amount-kurus-placeholder').data;
  Color? colorOf(WidgetTester tester, String key) =>
      part(tester, key).style!.color;

  /// Whether the caret is right after the lira digits (else in kuruş).
  bool caretInLira(WidgetTester tester) {
    final caret = tester.getRect(find.byKey(const Key('amount-caret')));
    final comma = tester.getRect(find.text(','));
    return caret.right <= comma.left;
  }

  BorderSide border(WidgetTester tester) {
    final card = tester.widget<Card>(
      find.descendant(
        of: find.byType(AmountInputCard),
        matching: find.byType(Card),
      ),
    );
    return (card.shape! as RoundedRectangleBorder).side;
  }

  testWidgets('empty: "₺0,00" all grey, no caret until focused', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(lira(tester), '0');
    expect(placeholder(tester), '00');
    expect(colorOf(tester, 'amount-lira'), AppColors.textSecondary);
    expect(
      colorOf(tester, 'amount-kurus-placeholder'),
      AppColors.textSecondary,
    );
    expect(find.byKey(const Key('amount-caret')), findsNothing);
  });

  testWidgets('tapping the card focuses it: border, decimal keyboard, caret '
      'in the lira zone', (tester) async {
    await pumpCard(tester);
    expect(border(tester).color, AppColors.border);

    await tapCard(tester);
    expect(border(tester).color, AppColors.primary);
    expect(border(tester).width, 2);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(
      tester.widget<TextField>(keysField()).keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );
    expect(caretInLira(tester), isTrue);

    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(border(tester).color, AppColors.border);
    expect(find.byKey(const Key('amount-caret')), findsNothing);
  });

  testWidgets('digits build the lira part with thousands separators', (
    tester,
  ) async {
    await pumpCard(tester);
    await tapCard(tester);

    await typeKeys(tester, '5');
    expect(lira(tester), '5');
    expect(lastKurus, 500);

    await typeKeys(tester, '000');
    expect(lira(tester), '5.000');
    expect(lastKurus, 500000);
    // Active zone in primary, ",00" untouched → grey.
    expect(colorOf(tester, 'amount-lira'), AppColors.primary);
    expect(
      colorOf(tester, 'amount-kurus-placeholder'),
      AppColors.textSecondary,
    );

    // Unfocused: normal color.
    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(colorOf(tester, 'amount-lira'), AppColors.textPrimary);
  });

  testWidgets('tapping ",00" types kuruş: ",2" + grey "0", then ",25"', (
    tester,
  ) async {
    await pumpCard(tester);
    await tapCard(tester);
    await typeKeys(tester, '50');

    await tester.tap(find.text(','));
    await tester.pump();
    expect(caretInLira(tester), isFalse);

    await typeKeys(tester, '2');
    expect(kurus(tester), '2');
    expect(placeholder(tester), '0');
    expect(colorOf(tester, 'amount-kurus'), AppColors.primary);
    expect(
      colorOf(tester, 'amount-kurus-placeholder'),
      AppColors.textSecondary,
    );
    expect(lastKurus, 5020);

    await typeKeys(tester, '5');
    expect(kurus(tester), '25');
    expect(placeholder(tester), '');
    expect(lastKurus, 5025);
    // The lira part is now the inactive zone.
    expect(colorOf(tester, 'amount-lira'), AppColors.textPrimary);

    // A third kuruş digit is ignored.
    await typeKeys(tester, '9');
    expect(lastKurus, 5025);

    // Tapping the lira part moves the caret back.
    await tester.tap(find.byKey(const Key('amount-lira')));
    await tester.pump();
    expect(caretInLira(tester), isTrue);
  });

  testWidgets('the comma key jumps to kuruş; backspace deletes there first', (
    tester,
  ) async {
    await pumpCard(tester);
    await tapCard(tester);
    await typeKeys(tester, '50,25');
    expect(lastKurus, 5025);

    await typeKeys(tester, '<');
    expect(kurus(tester), '2');
    await typeKeys(tester, '<');
    expect(kurus(tester), '');
    expect(caretInLira(tester), isFalse);

    // Kuruş empty: Backspace moves back to the lira zone, deleting nothing.
    await typeKeys(tester, '<');
    expect(caretInLira(tester), isTrue);
    expect(lira(tester), '50');

    await typeKeys(tester, '<');
    expect(lira(tester), '5');
    expect(lastKurus, 500);
  });

  testWidgets('the dot key works like the comma', (tester) async {
    await pumpCard(tester);
    await tapCard(tester);
    await typeKeys(tester, '7.5');
    expect(lastKurus, 750);
  });

  testWidgets('no leading zeros and max ₺10.000.000', (tester) async {
    await pumpCard(tester);
    await tapCard(tester);
    await typeKeys(tester, '00');
    expect(lira(tester), '0');

    await typeKeys(tester, '100000000'); // one digit too many
    expect(lira(tester), '10.000.000');
    expect(lastKurus, 1000000000);
  });

  testWidgets('a hardware Backspace works too', (tester) async {
    await pumpCard(tester);
    await tapCard(tester);
    await typeKeys(tester, '42');

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(lira(tester), '4');
  });

  testWidgets('no selection or handles: nothing editable is visible', (
    tester,
  ) async {
    await pumpCard(tester, initialKurus: 18340);
    final field = tester.widget<TextField>(keysField());
    expect(field.enableInteractiveSelection, isFalse);
    expect(field.showCursor, isFalse);
    expect(
      find.ancestor(of: keysField(), matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
    // A long press on the amount selects nothing and stays a normal tap.
    await tester.longPress(find.byKey(const Key('amount-lira')));
    await tester.pump();
    expect(lira(tester), '183');
  });

  testWidgets('an initial value shows naturally', (tester) async {
    await pumpCard(tester, initialKurus: 2200000);
    expect(lira(tester), '22.000');
    expect(placeholder(tester), '00');
    expect(colorOf(tester, 'amount-lira'), AppColors.textPrimary);
  });

  testWidgets('an initial value with kuruş', (tester) async {
    await pumpCard(tester, initialKurus: 18340);
    expect(lira(tester), '183');
    expect(kurus(tester), '40');
  });
}
