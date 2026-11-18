import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/amount_input.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Starts the app on a phone-sized screen and opens the Geçmiş tab.
  Future<void> openHistory(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Geçmiş'));
    await tester.pumpAndSettle();
  }

  Finder searchField() =>
      find.widgetWithText(TextField, 'Mağaza veya ürün ara');

  testWidgets('shows the month total and today\'s expenses', (tester) async {
    await openHistory(tester);

    expect(find.textContaining('₺13.680'), findsOneWidget);
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsOneWidget);
    expect(find.text('Market · Fiş'), findsWidgets);
  });

  testWidgets('"Fatura" chip shows only bills', (tester) async {
    await openHistory(tester);

    await tester.tap(find.text('Fatura'));
    await tester.pumpAndSettle();

    expect(find.text('Elektrik faturası'), findsOneWidget);
    expect(find.text('Doğalgaz faturası'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsNothing);
  });

  testWidgets('search with no match shows the empty state', (tester) async {
    await openHistory(tester);

    await tester.enterText(searchField(), 'zzz');
    await tester.pumpAndSettle();

    expect(find.text('Sonuç bulunamadı'), findsOneWidget);
    expect(find.text('Bugün'), findsNothing);
  });

  testWidgets('search "bim" finds BİM', (tester) async {
    await openHistory(tester);

    await tester.enterText(searchField(), 'bim');
    await tester.pumpAndSettle();

    // BİM's row (its badge also reads "BİM", so match the amount).
    expect(find.text('-₺246,30'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsNothing);
  });

  testWidgets('an expense added with + appears under Bugün', (tester) async {
    await openHistory(tester);

    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '45');
    await tester.enterText(
      find.widgetWithText(TextField, 'İsteğe bağlı'),
      'Sinema bileti',
    );
    await tester.tap(find.text('Eğlence'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    // Back on Geçmiş: the new expense is in today's group.
    expect(find.text('Sinema bileti'), findsOneWidget);
    expect(find.text('Eğlence · Elle'), findsOneWidget);
    expect(find.text('-₺45,00'), findsOneWidget);
  });
}
