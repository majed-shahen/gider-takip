import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  /// Starts the app on a phone-sized screen and opens Gider Ekle via "+".
  Future<void> openAddExpense(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
  }

  Finder amountField() => find.byType(TextField).first;

  bool saveEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
      .enabled;

  testWidgets('Kaydet needs an amount above 0 and a category', (tester) async {
    await openAddExpense(tester);
    expect(find.text('Gider ekle'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);

    // Amount only.
    await tester.enterText(amountField(), '25000');
    await tester.pump();
    expect(find.text('₺250,00'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);

    // Amount + category.
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isTrue);

    // Amount back to 0.
    await tester.enterText(amountField(), '');
    await tester.pump();
    expect(saveEnabled(tester), isFalse);

    // Category only (tapping the selected chip again clears it).
    await tester.enterText(amountField(), '500');
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('saving adds the expense to Home', (tester) async {
    await openAddExpense(tester);

    await tester.enterText(amountField(), '25000');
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
