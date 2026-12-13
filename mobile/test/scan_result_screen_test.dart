import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/owner_toggle.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/presentation/scan_result_screen.dart';
import 'package:mobile/features/scan/presentation/scan_screen.dart';
import 'package:mobile/features/scan/presentation/widgets/mini_owner_toggle.dart';
import 'package:mobile/features/scan/presentation/widgets/payer_picker.dart';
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

/// "Now" in these tests: the design receipt (16 Nov 2026) is in this
/// month, so Kaydet doesn't ask about a past month (task 41).
DateTime _now() => DateTime(2026, 11, 20, 12);

/// Home → Fiş tara → a photo is read → Tarama Sonucu.
Future<FakeBackend> _openResult(
  WidgetTester tester, {
  ScannedReceipt? receipt,
  FakeBackend? backend,
  DateTime Function() clock = _now,
}) async {
  backend = await pumpApp(
    tester,
    backend: (backend ?? FakeBackend())..clock = clock,
  );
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

/// A PersonTotals row: [label] and [amount] side by side.
Finder _personLine(String label, String amount) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Row &&
        w.children.last is Text &&
        (w.children.last as Text).data == amount,
  ),
);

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

const _aiNote =
    'AI ürünleri okudu ve kategorilere ayırdı. Kontrol edip düzelt.';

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

  testWidgets('a changed item category is saved and counted there', (
    tester,
  ) async {
    final backend = await _openResult(tester);

    // AI said Kişisel bakım; the user moves Şampuan to Temizlik.
    await _tapText(tester, 'Şampuan · ₺89,90');
    await tester.ensureVisible(find.text('Temizlik').last);
    await tester.tap(find.text('Temizlik').last);
    await tester.pump();
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    await _afterClose(tester);

    final saved = backend.receipts.saved.values.single.receipt;
    final shampoo = saved.items.singleWhere((i) => i.name == 'Şampuan');
    expect(shampoo.category, ExpenseCategory.temizlik);

    // The budget counts it under Temizlik (Deterjan 129,90 + Şampuan 89,90).
    final expense = backend.expenses
        .of(testUserId)
        .singleWhere((e) => e.receiptId != null);
    expect(expense.categoryParts[ExpenseCategory.temizlik], 21980);
    expect(expense.categoryParts[ExpenseCategory.kisiselBakim], isNull);
    expect(expense.categoryParts.values.fold(0, (a, b) => a + b), 38005);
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
      find
          .descendant(
            of: find.byType(ReceiptItemSheet),
            matching: find.byType(TextField),
          )
          .first,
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
    expect(
      find.text('Tarih okunamadı · bugün (20 Kasım) kullanılacak · 6 ürün'),
      findsOneWidget,
    );

    await tester.tap(find.text('ŞOK Market'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).last); // Tarih
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam')); // date picker: today
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Tarih okunamadı'), findsNothing);
    expect(find.textContaining(' · 6 ürün'), findsOneWidget);
  });

  group('a receipt from a past month asks first (task 41)', () {
    DateTime december() => DateTime(2026, 12, 13, 15);

    testWidgets('Tarihi değiştir edits; Bu aya kaydet counts it today', (
      tester,
    ) async {
      final backend = await _openResult(tester, clock: december);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu fiş 16 Kasım tarihli.'), findsOneWidget);
      await tester.tap(find.text('Tarihi değiştir'));
      await tester.pumpAndSettle();
      expect(find.text('Fiş bilgileri'), findsOneWidget);
      expect(backend.receipts.saved, isEmpty);
      await tester.tap(find.text('Kaydet').last); // the sheet, unchanged
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bu aya kaydet'));
      await tester.pumpAndSettle();
      await _afterClose(tester);

      final saved = backend.receipts.saved.values.single;
      expect(saved.countedAt, december());
      // The receipt keeps its printed date; the expense counts today.
      expect(saved.receipt.purchasedAt, DateTime(2026, 11, 16, 14, 32));
      expect(backend.expenses.of(testUserId).first.date, december());
    });

    testWidgets('another year names it; O tarihe kaydet keeps the date', (
      tester,
    ) async {
      final backend = await _openResult(
        tester,
        clock: () => DateTime(2027, 1, 5, 10),
      );

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu fiş 16 Kasım 2026 tarihli.'), findsOneWidget);
      await tester.tap(find.text('O tarihe kaydet'));
      await tester.pumpAndSettle();
      await _afterClose(tester);

      expect(backend.receipts.saved.values.single.countedAt, isNull);
      expect(
        backend.expenses.of(testUserId).first.date,
        DateTime(2026, 11, 16, 14, 32),
      );
    });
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

  testWidgets('no group: "Ortak" explains how to get one', (tester) async {
    final backend = FakeBackend();
    backend.groups.groups.clear();
    await _openResult(tester, backend: backend);

    await tester.tap(find.text('Ortak').first);
    await tester.pump();

    expect(find.text(OwnerToggle.noGroupHint), findsOneWidget);
    expect(find.text('Hangi grup?'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Kaydet'), findsOneWidget);
  });

  group('"Ortak" items', () {
    /// Marks every design item except Şampuan (index 4) "Ortak", like the
    /// mockup: Benim payım ₺89,90, Ortak ₺290,15.
    Future<void> shareAllButShampoo(WidgetTester tester) async {
      for (final i in [0, 1, 2, 3, 5]) {
        final toggle = find.text('Ortak').at(i);
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
    }

    bool enabled(WidgetTester tester, String label) => tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .enabled;

    testWidgets('two groups: pick one, then "Kaydet ve böl" saves both', (
      tester,
    ) async {
      final backend = await _openResult(tester);
      await shareAllButShampoo(tester);

      expect(
        find.text('Benim payım: ₺89,90', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Ortak: ₺290,15', findRichText: true), findsOneWidget);
      expect(find.text('Hangi grup?'), findsOneWidget);
      expect(find.text('Ortak ürünler için bir grup seç.'), findsOneWidget);
      expect(enabled(tester, 'Kaydet ve böl'), isFalse);

      await _tapText(tester, 'Kuzeykent Evi');
      // ₺89,90 + my share of ₺290,15 between 3 (₺96,71 + the 2 leftover
      // kuruş, as the payer) = ₺186,63.
      expect(
        find.text('Kuzeykent Evi · 3 kişi · toplam payın ₺186,63'),
        findsOneWidget,
      );
      expect(enabled(tester, 'Kaydet ve böl'), isTrue);

      await tester.tap(find.text('Kaydet ve böl'));
      await tester.pumpAndSettle();
      await _afterClose(tester);

      expect(
        find.text('Fiş kaydedildi · 6 ürün · payın ₺186,63'),
        findsOneWidget,
      );
      expect(backend.receipts.saved.values.single.groupId, 'group-kuzeykent');
      final group = backend.expenses.groupRows.single;
      expect(group.expense.amountKurus, 29015);
      expect(group.shares[testUserId], 9673);
      expect(
        backend.expenses.of(testUserId).first.amountKurus,
        8990, // the Ben part (Şampuan)
      );
    });

    testWidgets('one group: chosen by itself; back to Ben undoes it', (
      tester,
    ) async {
      final backend = FakeBackend();
      backend.groups.groups.removeAt(1); // only Kuzeykent Evi is left
      await _openResult(tester, backend: backend);

      await tester.tap(find.text('Ortak').first); // Ekmek
      await tester.pumpAndSettle();
      expect(find.text('Hangi grup?'), findsNothing);
      // ₺365,05 + ₺5,00 (₺15,00 / 3) = ₺370,05.
      expect(
        find.text('Kuzeykent Evi · 3 kişi · toplam payın ₺370,05'),
        findsOneWidget,
      );
      expect(enabled(tester, 'Kaydet ve böl'), isTrue);

      await tester.tap(find.text('Ben').first);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Kaydet'), findsOneWidget);
      expect(find.textContaining('toplam payın'), findsNothing);
    });
  });

  testWidgets('"Kişi…": picked members are saved; a new group resets them', (
    tester,
  ) async {
    final backend = await _openResult(tester);
    // The chip on the item row, and the checkbox in the picker ("Ahmet"
    // is also a person row under the items).
    final ahmetChip = find.descendant(
      of: find.byType(MiniOwnerToggle),
      matching: find.text('Ahmet'),
    );
    Future<void> pickAhmet() async {
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Ahmet'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Tamam');
    }

    Future<void> tapFirstKisi() async {
      await tester.ensureVisible(find.text('Kişi…').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kişi…').first);
      await tester.pumpAndSettle();
    }

    // Two groups, none picked yet: Ekmek becomes Ortak, pick a group first.
    await tapFirstKisi();
    expect(find.text('Önce grubu seç, sonra kişileri.'), findsOneWidget);
    await _tapText(tester, 'Kuzeykent Evi');

    // Ekmek (₺15,00) only for Ahmet: my part of it is ₺0.
    await tapFirstKisi();
    await pickAhmet();
    // One person: their name on the chip.
    expect(ahmetChip, findsOneWidget);
    expect(
      find.text('Kuzeykent Evi · 3 kişi · toplam payın ₺365,05'),
      findsOneWidget,
    );
    // Per person: me the Ben items (₺365,05), Ahmet Ekmek, Yusuf nothing.
    expect(_personLine('Sen', '₺365,05'), findsOneWidget);
    expect(_personLine('Ahmet', '₺15,00'), findsOneWidget);
    expect(_personLine('Yusuf', '₺0,00'), findsOneWidget);
    expect(_personLine('Toplam', '₺380,05'), findsOneWidget);

    // Another group: Ahmet isn't in it, Ekmek goes back to Ortak.
    await _tapText(tester, 'Yurt · Oda 204');
    expect(ahmetChip, findsNothing);
    await _tapText(tester, 'Kuzeykent Evi');
    await tapFirstKisi();
    await pickAhmet();

    await _tapText(tester, 'Kaydet ve böl');
    await _afterClose(tester);
    final saved = backend.receipts.saved.values.single;
    expect(saved.receipt.items.first.sharedWith, ['user-ahmet']);
  });

  testWidgets('"Ödeyen": another member paid (task 44)', (tester) async {
    final backend = await _openResult(tester);
    await _tapText(tester, 'Sen');
    // Grouped by room; picking Ahmet also picks Kuzeykent Evi.
    expect(find.text('Kim ödedi?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Ahmet').first);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(PayerButton),
        matching: find.text('Ahmet'),
      ),
      findsOneWidget,
    );
    // Every item is Ortak; the first segment is the payer's.
    expect(
      find.descendant(
        of: find.byType(MiniOwnerToggle),
        matching: find.text('Ahmet'),
      ),
      findsWidgets,
    );
    expect(find.textContaining('(ödedi)'), findsOneWidget);

    await _tapText(tester, 'Kaydet ve böl');
    await _afterClose(tester);
    final id = backend.receipts.saved.keys.single;
    expect(backend.receipts.paidBy[id], 'user-ahmet');
    expect(backend.receipts.saved[id]!.groupId, 'group-kuzeykent');
    expect(
      backend.receipts.saved[id]!.receipt.items.every((i) => i.shared),
      isTrue,
    );
  });

  testWidgets('a total over ₺20.000 asks first; Düzelt saves nothing', (
    tester,
  ) async {
    final backend = await _openResult(
      tester,
      receipt: _designReceipt(
        items: const [
          ScannedItem(
            name: 'Laptop',
            totalKurus: 3500000,
            category: ExpenseCategory.diger,
          ),
        ],
      ),
    );
    await _tapText(tester, 'Kaydet');
    expect(find.text('Tutarı kontrol et'), findsOneWidget);
    await tester.tap(find.text('Düzelt'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanResultScreen), findsOneWidget);
    expect(backend.receipts.saved, isEmpty);

    await _tapText(tester, 'Kaydet');
    await tester.tap(find.widgetWithText(TextButton, 'Kaydet'));
    await tester.pumpAndSettle();
    await _afterClose(tester);
    expect(backend.receipts.saved, hasLength(1));
  });
}
