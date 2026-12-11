import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/owner_toggle.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/presentation/scan_result_screen.dart';
import 'package:mobile/features/scan/presentation/scan_screen.dart';
import 'package:mobile/features/scan/presentation/widgets/receipt_item_sheet.dart';
import 'package:mobile/features/scan/presentation/widgets/receipt_photo_viewer.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';
import 'scan_receipt_logic_test.dart' show designItems;

/// A valid 1×1 PNG (the "photo").
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// The design's ŞOK receipt (6 items, ₺380,05) as the function returns it.
ScannedReceipt _designReceipt({List<ScannedItem>? items}) => ScannedReceipt(
  status: ScanStatus.ok,
  merchant: 'ŞOK Market',
  badge: 'ŞOK',
  purchasedAt: DateTime(2026, 11, 16, 14, 32),
  totalKurus: 38005,
  items: items ?? designItems(),
  model: 'gemini-3.5-flash-lite',
);

/// Home → Fiş tara → a photo is read → Tarama Sonucu.
Future<FakeBackend> _openResult(
  WidgetTester tester, {
  ScannedReceipt? receipt,
}) async {
  final backend = await pumpApp(tester);
  await tester.tap(find.text('Fiş tara'));
  await tester.pumpAndSettle();

  backend.receipts.nextAnswer = receipt ?? _designReceipt();
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(ScanScreen)),
  ).read(scanControllerProvider.notifier);
  await tester.runAsync(() => controller.scanPhoto(_png, 'png'));
  await tester.pumpAndSettle();
  expect(find.byType(ScanResultScreen), findsOneWidget);
  return backend;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Taps Geri (scrolled into view first: the header scrolls with the list).
Future<void> _back(WidgetTester tester) async {
  await tester.ensureVisible(find.byTooltip('Geri'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Geri'));
  await tester.pumpAndSettle();
}

/// The scan ran inside runAsync, so Fiş tara's "await push(Tarama Sonucu)"
/// resumes on real time: let it run (it deletes the unsaved photo).
Future<void> _afterClose(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

const _aiNote = 'AI ürünleri okudu ve kategorilere ayırdı. Kontrol edip düzelt.';

void main() {
  testWidgets('shows the receipt like the mockup', (tester) async {
    await _openResult(tester);

    expect(find.text('Fişi kontrol et'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsOneWidget);
    expect(find.text('16 Kasım 2026 · 6 ürün'), findsOneWidget);
    expect(find.text('₺380,05'), findsOneWidget);
    expect(find.text(_aiNote), findsOneWidget);
    expect(find.text('Ekmek · ₺15,00'), findsOneWidget);
    expect(find.text("Yumurta 10'lu · ₺64,00"), findsOneWidget);
    expect(find.text('Ben'), findsNWidgets(6));
    expect(find.textContaining('Benim payım'), findsOneWidget);
    expect(find.byTooltip('Fişin fotoğrafı'), findsOneWidget);
  });

  testWidgets('a correct scan saves with one tap: Home + SnackBar', (
    tester,
  ) async {
    final backend = await _openResult(tester);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    await _afterClose(tester);

    expect(find.text('Fiş kaydedildi · 6 ürün · ₺380,05'), findsOneWidget);
    expect(find.byType(ScanResultScreen), findsNothing);
    expect(find.byType(ScanScreen), findsNothing);
    expect(backend.receipts.saved, hasLength(1));
    // The saved receipt keeps its photo.
    expect(backend.receipts.deleted, isEmpty);
  });

  testWidgets('editing an amount updates the mismatch banner; delete works', (
    tester,
  ) async {
    await _openResult(tester);

    await _tapText(tester, 'Ekmek · ₺15,00');
    expect(find.text('Ürünü düzenle'), findsOneWidget);
    await enterAmount(tester, '25', backspaces: 2);
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Ekmek · ₺25,00'), findsOneWidget);
    expect(find.text(_aiNote), findsNothing);
    expect(find.textContaining('₺10,00 fark var'), findsOneWidget);

    await _tapText(tester, 'Ekmek · ₺25,00');
    await tester.tap(find.text('Ürünü sil'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ekmek'), findsNothing);
    expect(find.text('Ben'), findsNWidgets(5));
  });

  testWidgets('the sheet shows the printed name', (tester) async {
    final items = [...designItems()];
    items[1] = const ScannedItem(
      name: 'Süt 1L',
      rawName: 'SUT 1L',
      totalKurus: 3850,
      category: ExpenseCategory.market,
    );
    await _openResult(tester, receipt: _designReceipt(items: items));

    await _tapText(tester, 'Süt 1L · ₺38,50');
    expect(find.text('Fişte: SUT 1L'), findsOneWidget);
  });

  testWidgets('"+ Ürün ekle" adds an item', (tester) async {
    await _openResult(tester);

    await _tapText(tester, 'Ürün ekle');
    expect(find.text('Ürün ekle'), findsWidgets);
    await tester.enterText(
      find.descendant(
        of: find.byType(ReceiptItemSheet),
        matching: find.byType(TextField),
      ).first,
      'Poşet',
    );
    await enterAmount(tester, '0,25');
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Poşet · ₺0,25'), findsOneWidget);
    expect(find.text('Ben'), findsNWidgets(7));
  });

  testWidgets('a price-missing row is highlighted and blocks Kaydet', (
    tester,
  ) async {
    final items = [...designItems()];
    items[0] = const ScannedItem(
      name: 'Ekmek',
      totalKurus: 0,
      category: ExpenseCategory.market,
      warning: ScanWarning.priceMissing,
    );
    await _openResult(tester, receipt: _designReceipt(items: items));

    expect(find.text('Fiyat okunamadı'), findsOneWidget);
    expect(
      find.text('Fiyatı okunamayan ürünü düzelt ya da sil.'),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Kaydet'),
    );
    expect(save.onPressed, isNull);

    await _tapText(tester, 'Ekmek · ₺0,00');
    await enterAmount(tester, '15');
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Fiyat okunamadı'), findsNothing);
    expect(find.text(_aiNote), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('tapping the card edits the shop name', (tester) async {
    final backend = await _openResult(tester);

    await tester.tap(find.text('ŞOK Market'));
    await tester.pumpAndSettle();
    expect(find.text('Fiş bilgileri'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'ŞOK Market'),
      'Migros Jet',
    );
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Migros Jet'), findsOneWidget);
    expect(find.text('MİGR'), findsOneWidget);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final saved = backend.receipts.saved.values.single.receipt;
    expect(saved.merchant, 'Migros Jet');
    expect(saved.badge, 'MİGR');
  });

  testWidgets('no date on the receipt: shown, and a date can be set', (
    tester,
  ) async {
    await _openResult(
      tester,
      receipt: ScannedReceipt(
        status: ScanStatus.ok,
        merchant: 'ŞOK Market',
        badge: 'ŞOK',
        totalKurus: 38005,
        items: designItems(),
      ),
    );
    expect(find.text('Tarih okunamadı · 6 ürün'), findsOneWidget);

    await tester.tap(find.text('ŞOK Market'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).last); // Tarih
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam')); // date picker: today
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Tarih okunamadı · 6 ürün'), findsNothing);
    expect(find.textContaining(' · 6 ürün'), findsOneWidget);
  });

  testWidgets('back with edits asks; Çık deletes the photo', (tester) async {
    final backend = await _openResult(tester);
    await _tapText(tester, 'Ekmek · ₺15,00');
    await tester.tap(find.text('Ürünü sil'));
    await tester.pumpAndSettle();

    await _back(tester);
    expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanResultScreen), findsOneWidget);
    expect(backend.receipts.deleted, isEmpty);

    await _back(tester);
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();
    await _afterClose(tester);
    expect(find.byType(ScanResultScreen), findsNothing);
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(backend.receipts.deleted, hasLength(1));
    expect(backend.receipts.saved, isEmpty);
  });

  testWidgets('back without edits closes at once and deletes the photo', (
    tester,
  ) async {
    final backend = await _openResult(tester);

    await _back(tester);
    await _afterClose(tester);

    expect(find.text('Değişiklikler kaydedilmedi'), findsNothing);
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(backend.receipts.deleted, hasLength(1));
  });

  testWidgets('the thumbnail opens a zoomable photo', (tester) async {
    await _openResult(tester);

    await tester.tap(find.byTooltip('Fişin fotoğrafı'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptPhotoViewer), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptPhotoViewer), findsNothing);
    expect(find.byType(ScanResultScreen), findsOneWidget);
  });

  testWidgets('"Ortak" explains that groups come later', (tester) async {
    await _openResult(tester);

    await tester.tap(find.text('Ortak').first);
    await tester.pump();

    expect(find.text(OwnerToggle.comingSoonHint), findsOneWidget);
    expect(find.text('Ben'), findsNWidgets(6));
  });
}
