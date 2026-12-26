import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/amount_input_card.dart';
import 'package:mobile/features/scan/presentation/scan_screen.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';

import 'helpers/amount_input.dart';
import 'helpers/pump_app.dart';
import 'scan_repository_test.dart' show okAnswer;

// Task 49: Android kills Payım in the background (MIUI "camera boost").
// restartAndRestore() throws the whole widget tree and its state away and
// builds it again from the data Android saved, like a new process; the fake
// backend survives, like the database.
void main() {
  testWidgets('a tab comes back after the app was killed', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Geçmiş'));
    await tester.pumpAndSettle();
    expect(find.text('Mağaza veya ürün ara'), findsOneWidget);

    await tester.restartAndRestore();
    await tester.pumpAndSettle();

    expect(find.text('Mağaza veya ürün ara'), findsOneWidget);
  });

  testWidgets('Gider Ekle comes back with its draft, above Home', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '183,40');
    await tester.tap(find.text('Market'));
    await tester.enterText(
      find.widgetWithText(TextField, 'İsteğe bağlı'),
      'Pazar alışverişi',
    );
    await tester.pump();

    await tester.restartAndRestore();
    await tester.pumpAndSettle();

    final amount = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AmountInputCard),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data ?? '')
        .where((t) => t != 'Tutar')
        .join();
    expect(amount, '₺183,40');
    expect(find.text('Pazar alışverişi'), findsOneWidget);
    // Amount + category = Kaydet is enabled, so the category came back too.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
          .enabled,
      isTrue,
    );

    // Closing still leads to Home (the stack came back, not only the page).
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.text('Son harcamalar'), findsOneWidget);
  });

  testWidgets('an open receipt review comes back; leaving it deletes the '
      'photo', (tester) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.text('Fiş tara'));
    await tester.pumpAndSettle();
    backend.receipts.nextJson = okAnswer();
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );
    await tester.runAsync(
      () =>
          ProviderScope.containerOf(tester.element(find.byType(ScanScreen)))
              .read(scanControllerProvider.notifier)
              .scanPhoto(png, 'png'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fişi kontrol et'), findsOneWidget);
    final photo = backend.receipts.photos.single;

    await tester.restartAndRestore();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // The same scan again: its items, its photo kept, nothing scanned again.
    expect(find.text('Fişi kontrol et'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsOneWidget);
    expect(backend.receipts.photos, [photo]);
    expect(backend.receipts.scanned, hasLength(1));

    // Back without saving still cleans up, like after a normal scan.
    await tester.tap(find.byTooltip('Geri'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(backend.receipts.deleted, [photo]);
  });
}
