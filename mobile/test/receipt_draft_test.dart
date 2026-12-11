import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/scan/data/receipt_draft.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

import 'scan_receipt_logic_test.dart' show designItems;

/// The design's ŞOK receipt (6 items, ₺380,05), as scanned.
ReceiptDraft designDraft({
  int totalKurus = 38005,
  List<ScannedItem>? items,
  Set<ScanWarning> warnings = const {},
  bool noDate = false,
}) => ReceiptDraft.fromScan(
  ScannedReceipt(
    status: ScanStatus.ok,
    merchant: 'ŞOK Market',
    badge: 'ŞOK',
    purchasedAt: noDate ? null : DateTime(2026, 11, 16, 14, 32),
    totalKurus: totalKurus,
    items: items ?? designItems(),
    warnings: warnings,
    model: 'gemini-3.5-flash-lite',
  ),
);

/// The design items with item [index] replaced by [item].
List<ScannedItem> _withItem(int index, ScannedItem item) =>
    [...designItems()]..[index] = item;

void main() {
  test('an untouched correct scan can be saved as it is', () {
    final draft = designDraft();
    expect(draft.edited, isFalse);
    expect(draft.blockReason, isNull);
    expect(draft.mismatchMessage, isNull);
    expect(draft.paidKurus, 38005);
    expect(draft.split.mineKurus, 38005);
    expect(draft.split.sharedKurus, 0);
    expect(draft.badge, 'ŞOK');
  });

  test('the mismatch banner follows item edits live', () {
    var draft = designDraft();
    final bread = draft.items[0];

    draft = draft.updateItem(0, bread.copyWith(totalKurus: 2500));
    expect(draft.edited, isTrue);
    expect(draft.mismatchMessage, contains('₺10,00 fark var'));

    draft = draft.updateItem(0, bread.copyWith(totalKurus: bread.totalKurus));
    expect(draft.mismatchMessage, isNull);
  });

  test('a mismatch is only a warning: it does not block saving', () {
    final draft = designDraft(totalKurus: 40000);
    expect(draft.mismatchMessage, isNotNull);
    expect(draft.blockReason, isNull);
  });

  test('editing an item clears its warning', () {
    final draft = designDraft(
      items: _withItem(
        0,
        const ScannedItem(
          name: 'Ekmek',
          totalKurus: 1500,
          category: ExpenseCategory.market,
          warning: ScanWarning.quantityMismatch,
        ),
      ),
    );
    expect(draft.items.first.warning, ScanWarning.quantityMismatch);

    final edited = draft.updateItem(0, draft.items.first.copyWith());
    expect(edited.items.first.warning, isNull);
  });

  test('Ben ↔ Ortak: the split follows, and a warning stays', () {
    final draft = designDraft(
      items: _withItem(
        0,
        const ScannedItem(
          name: 'Ekmek',
          totalKurus: 1500,
          category: ExpenseCategory.market,
          warning: ScanWarning.quantityMismatch,
        ),
      ),
    );
    expect(draft.hasShared, isFalse);

    final shared = draft.setShared(0, true);
    expect(shared.edited, isTrue);
    expect(shared.hasShared, isTrue);
    expect(shared.items.first.shared, isTrue);
    // Who it's for doesn't say it was read right.
    expect(shared.items.first.warning, ScanWarning.quantityMismatch);
    expect(shared.split.sharedKurus, 1500);
    expect(shared.split.mineKurus, 38005 - 1500);

    expect(shared.setShared(0, false).hasShared, isFalse);
  });

  test('remove and add items', () {
    var draft = designDraft().removeItem(0);
    expect(draft.items, hasLength(5));
    expect(draft.mismatchMessage, isNotNull);

    draft = draft.addItem(
      const ScannedItem(
        name: 'Ekmek',
        totalKurus: 1500,
        category: ExpenseCategory.market,
      ),
    );
    expect(draft.items, hasLength(6));
    expect(draft.mismatchMessage, isNull);
  });

  test('an item still at ₺0 blocks saving until fixed or deleted', () {
    final draft = designDraft(
      items: _withItem(
        0,
        const ScannedItem(
          name: 'Ekmek',
          totalKurus: 0,
          category: ExpenseCategory.market,
          warning: ScanWarning.priceMissing,
        ),
      ),
    );
    expect(draft.blockReason, 'Fiyatı okunamayan ürünü düzelt ya da sil.');

    expect(
      draft
          .updateItem(0, draft.items.first.copyWith(totalKurus: 1500))
          .blockReason,
      isNull,
    );
    expect(draft.removeItem(0).blockReason, isNull);
  });

  test('no items or no shop name blocks saving', () {
    var draft = designDraft();
    for (var i = 0; i < 6; i++) {
      draft = draft.removeItem(0);
    }
    expect(draft.blockReason, 'En az bir ürün olmalı.');
    expect(designDraft().withMerchant('  ').blockReason, 'Mağaza adını yaz.');
  });

  test('no printed total: nothing to compare, saved with total 0', () {
    final draft = designDraft(
      totalKurus: 0,
      warnings: {ScanWarning.totalMissing},
    );
    expect(draft.totalMissing, isTrue);
    expect(draft.mismatchMessage, isNull);
    expect(draft.blockReason, isNull);
    // save_receipt then stores the items total as the receipt total.
    expect(draft.toReceipt().totalKurus, 0);
  });

  test('a new shop name brings its badge', () {
    final draft = designDraft().withMerchant('migros jet');
    expect(draft.merchant, 'migros jet');
    expect(draft.badge, 'MİGR');
    expect(draft.toReceipt().badge, 'MİGR');
    expect(badgeFor('a101 kapıda'), 'A101');
    expect(badgeFor('...'), isNull);
  });

  test('withDate sets the date; no date stays null until chosen', () {
    final noDate = designDraft(noDate: true);
    expect(noDate.dateMissing, isTrue);
    expect(noDate.toReceipt().purchasedAt, isNull);

    final dated = noDate.withDate(DateTime(2026, 11, 20, 12));
    expect(dated.dateMissing, isFalse);
    expect(dated.toReceipt().purchasedAt, DateTime(2026, 11, 20, 12));
  });

  test('toReceipt carries the reviewed values', () {
    final draft = designDraft()
        .withMerchant('ŞOK Kastamonu')
        .updateItem(1, designItems()[1].copyWith(name: 'Süt'));
    final receipt = draft.toReceipt();
    expect(receipt.status, ScanStatus.ok);
    expect(receipt.merchant, 'ŞOK Kastamonu');
    expect(receipt.items[1].name, 'Süt');
    expect(receipt.totalKurus, 38005);
    expect(receipt.model, 'gemini-3.5-flash-lite');
  });
}
