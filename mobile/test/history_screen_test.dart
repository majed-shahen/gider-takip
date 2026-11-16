import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  /// Starts the app on a phone-sized screen and opens the Geçmiş tab.
  Future<void> openHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();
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
    expect(find.text('İnternet faturası'), findsOneWidget);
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
    await tester.enterText(find.byType(TextField).first, '4500');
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
