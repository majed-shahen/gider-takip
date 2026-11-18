import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/amount_input_card.dart';

import 'helpers/amount_input.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Starts the app on a phone-sized screen and opens Gider Ekle via "+".
  Future<void> openAddExpense(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
      .enabled;

  /// The amount as the card shows it: its visible parts joined ("₺250,00").
  String shownAmount(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(AmountInputCard),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? '')
      .where((t) => t != 'Tutar')
      .join();

  testWidgets('Kaydet needs an amount above 0 and a category', (tester) async {
    await openAddExpense(tester);
    expect(find.text('Gider ekle'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);

    // Amount only.
    await enterAmount(tester, '250');
    expect(shownAmount(tester), '₺250,00');
    expect(saveEnabled(tester), isFalse);

    // Amount + category.
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isTrue);

    // Amount back to 0 (3 backspaces).
    await enterAmount(tester, '', backspaces: 3);
    expect(shownAmount(tester), '₺0,00');
    expect(saveEnabled(tester), isFalse);

    // Category only (tapping the selected chip again clears it).
    await enterAmount(tester, '5');
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('saving adds the expense to Home', (tester) async {
    await openAddExpense(tester);

    await enterAmount(tester, '250');
    await tester.tap(find.text('Yeme-İçme'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    // Back on Home: the new expense is the newest row.
    expect(find.text('Son harcamalar'), findsOneWidget);
    expect(find.text('Yeme-İçme'), findsOneWidget);
    expect(find.text('Yeme-İçme · Elle eklendi'), findsOneWidget);
    expect(find.text('-₺250,00'), findsOneWidget);

    // Balance card: ₺22.000 − ₺13.680 − ₺250 = ₺8.070,00.
    expect(find.text('₺8.070,00'), findsOneWidget);
    expect(find.text('₺13.930'), findsOneWidget);

    // Still only 3 rows: the oldest of them dropped off.
    expect(find.text('Elektrik faturası'), findsNothing);
  });
}
