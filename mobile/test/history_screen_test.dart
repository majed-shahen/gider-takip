import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/presentation/receipt_detail_screen.dart';
import 'package:mobile/features/scan/presentation/widgets/category_tag.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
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

  group('receipt detail (task 30)', () {
    const photoPath = '$testUserId/receipt-test.jpg';

    /// A saved receipt from today: Ekmek (Ben) and Deterjan (Ortak).
    Future<FakeBackend> saveReceipt() async {
      final backend = FakeBackend();
      await backend.receipts.save(
        receiptId: 'receipt-test',
        imagePath: photoPath,
        groupId: 'group-kuzeykent',
        receipt: ScannedReceipt(
          status: ScanStatus.ok,
          merchant: 'Test Bakkal',
          purchasedAt: DateTime.now(),
          totalKurus: 8400,
          discountKurus: 600,
          items: const [
            ScannedItem(
              name: 'Ekmek',
              totalKurus: 3000,
              category: ExpenseCategory.market,
            ),
            ScannedItem(
              name: 'Deterjan',
              totalKurus: 6000,
              category: ExpenseCategory.temizlik,
              shared: true,
            ),
          ],
        ),
      );
      return backend;
    }

    testWidgets('tapping a receipt row opens everything on it', (tester) async {
      final backend = await saveReceipt();
      await pumpApp(tester, backend: backend);
      await tester.tap(find.text('Geçmiş'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Bakkal').first);
      await tester.pumpAndSettle();

      expect(find.byType(ReceiptDetailScreen), findsOneWidget);
      expect(find.text('Ekmek · ₺30,00'), findsOneWidget);
      expect(find.text('Deterjan · ₺60,00'), findsOneWidget);
      // Two item rows + two "Bütçene etkisi" rows (Market, Temizlik).
      expect(find.byType(CategoryTag), findsNWidgets(4));
      expect(find.text('Sen'), findsWidgets);
      expect(find.text('Fiş indirimi'), findsOneWidget);
      expect(find.text('−₺6,00'), findsOneWidget);
      expect(find.text('Toplam'), findsOneWidget);
      // The discount (₺6) splits 2 : 4 between Ben (₺28) and Ortak (₺56).
      // Per person: me ₺28,00 + my third of ₺56,00 (₺18,66, +2 kuruş
      // leftover as payer); Ahmet and Yusuf ₺18,66 each.
      expect(_amountLine('Sen', '₺46,68'), findsOneWidget);
      expect(_amountLine('Ahmet', '₺18,66'), findsOneWidget);
      expect(_amountLine('Yusuf', '₺18,66'), findsOneWidget);
      expect(find.text('Sadece bana'), findsNothing);
      expect(find.text('Benim payım'), findsNothing);
      await tester.ensureVisible(find.text('Bütçene etkisi'));
      expect(find.text('Bütçene etkisi'), findsOneWidget);
      // Bütçene etkisi adds up to my ₺46,68: Market ₺28,00, Temizlik ₺18,68.
      expect(find.text('₺28,00'), findsOneWidget);
      expect(find.text('₺18,68'), findsOneWidget);

      // No signed link (the fake answers null): the photo just hides.
      expect(backend.receipts.photoUrlRequests, [photoPath]);
      expect(find.bySemanticsLabel('Fişin fotoğrafı'), findsNothing);
    });

    testWidgets('a receipt without Ortak items keeps the summary simple', (
      tester,
    ) async {
      final backend = FakeBackend();
      await backend.receipts.save(
        receiptId: 'receipt-solo',
        imagePath: photoPath,
        receipt: ScannedReceipt(
          status: ScanStatus.ok,
          merchant: 'Test Bakkal',
          purchasedAt: DateTime.now(),
          totalKurus: 3000,
          items: const [
            ScannedItem(
              name: 'Ekmek',
              totalKurus: 3000,
              category: ExpenseCategory.market,
            ),
          ],
        ),
      );
      await pumpApp(tester, backend: backend);
      await tester.tap(find.text('Geçmiş'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test Bakkal'));
      await tester.pumpAndSettle();

      expect(_amountLine('Toplam', '₺30,00'), findsOneWidget);
      expect(_amountLine('Sen', '₺30,00'), findsNothing);
      expect(find.text('Ortak'), findsNothing);
    });

    testWidgets('a row without a saved receipt opens nothing', (tester) async {
      await openHistory(tester);

      // The sample ŞOK row has no receipt id (like a manual expense).
      await tester.tap(find.text('ŞOK Market'));
      await tester.pumpAndSettle();

      expect(find.byType(ReceiptDetailScreen), findsNothing);
    });
  });
}

/// A summary line on the Fiş detail: [label] and [amount] in one row.
Finder _amountLine(String label, String amount) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Row &&
        w.children.last is Text &&
        (w.children.last as Text).data == amount,
  ),
);
