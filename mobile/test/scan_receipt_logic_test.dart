import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/uuid.dart';
import 'package:mobile/features/scan/data/receipt_math.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

/// The ŞOK receipt from ScanResult.dc.html (₺380,05).
List<ScannedItem> designItems() => const [
  ScannedItem(
    name: 'Ekmek',
    totalKurus: 1500,
    category: ExpenseCategory.market,
  ),
  ScannedItem(
    name: 'Süt 1L',
    totalKurus: 3850,
    category: ExpenseCategory.market,
  ),
  ScannedItem(
    name: 'Domates 1kg',
    totalKurus: 4275,
    category: ExpenseCategory.sebzeMeyve,
  ),
  ScannedItem(
    name: 'Deterjan 3kg',
    totalKurus: 12990,
    category: ExpenseCategory.temizlik,
  ),
  ScannedItem(
    name: 'Şampuan',
    totalKurus: 8990,
    category: ExpenseCategory.kisiselBakim,
  ),
  ScannedItem(
    name: "Yumurta 10'lu",
    totalKurus: 6400,
    category: ExpenseCategory.market,
  ),
];

/// The scan-receipt function's answer for that receipt.
Map<String, dynamic> designJson() => {
  'status': 'ok',
  'merchant': 'ŞOK Market',
  'badge': 'ŞOK',
  'purchased_at': '2026-11-16T14:32:00+03:00',
  'total_kurus': 38005,
  'discount_kurus': 0,
  'model': 'gemini-3.5-flash-lite',
  'warnings': <String>[],
  'items': [
    {
      'raw_name': 'SUT 1L',
      'name': 'Süt 1L',
      'quantity': 1,
      'total_kurus': 3850,
      'category': 'market',
    },
    {
      'raw_name': 'DOMATES KG',
      'name': 'Domates',
      'quantity': 0.85,
      'total_kurus': 4275,
      'category': 'sebzeMeyve',
      'warning': 'quantity_mismatch',
    },
  ],
};

void main() {
  group('ScannedReceipt.fromJson', () {
    test('reads the receipt and its items', () {
      final r = ScannedReceipt.fromJson(designJson());

      expect(r.status, ScanStatus.ok);
      expect(r.merchant, 'ŞOK Market');
      expect(r.badge, 'ŞOK');
      expect(r.purchasedAt, DateTime.utc(2026, 11, 16, 11, 32).toLocal());
      expect(r.totalKurus, 38005);
      expect(r.model, 'gemini-3.5-flash-lite');
      expect(r.items, hasLength(2));
      expect(r.items[0].rawName, 'SUT 1L');
      expect(r.items[0].name, 'Süt 1L');
      expect(r.items[0].quantity, 1.0);
      expect(r.items[1].category, ExpenseCategory.sebzeMeyve);
      expect(r.items[1].warning, ScanWarning.quantityMismatch);
      expect(r.items.every((i) => !i.shared), isTrue); // all "Ben"
    });

    test('unreadable / not a receipt carry no data', () {
      expect(
        ScannedReceipt.fromJson({'status': 'unreadable'}).status,
        ScanStatus.unreadable,
      );
      final r = ScannedReceipt.fromJson({'status': 'not_receipt'});
      expect(r.status, ScanStatus.notReceipt);
      expect(r.items, isEmpty);
    });

    test('missing date, unknown category and warnings are tolerated', () {
      final json = designJson()
        ..['purchased_at'] = null
        ..['warnings'] = ['date_missing', 'something_new'];
      (json['items'] as List)[0]['category'] = 'uzay';

      final r = ScannedReceipt.fromJson(json);
      expect(r.purchasedAt, isNull);
      expect(r.warnings, {ScanWarning.dateMissing});
      expect(r.items[0].category, ExpenseCategory.diger);
    });

    test('an answer outside the contract is a FormatException', () {
      expect(
        () => ScannedReceipt.fromJson({'status': 'maybe'}),
        throwsFormatException,
      );
      // Money must already be kuruş integers, never "38,50" or 38.5.
      expect(
        () => ScannedReceipt.fromJson(designJson()..['total_kurus'] = 380.05),
        throwsFormatException,
      );
      final negative = designJson();
      (negative['items'] as List)[0]['total_kurus'] = -500;
      expect(() => ScannedReceipt.fromJson(negative), throwsFormatException);
      expect(
        () => ScannedReceipt.fromJson(designJson()..['merchant'] = '  '),
        throwsFormatException,
      );
      expect(
        () => ScannedReceipt.fromJson(designJson()..remove('items')),
        throwsFormatException,
      );
    });

    test('editing an item clears its warning', () {
      final item = ScannedReceipt.fromJson(designJson()).items[1];
      final edited = item.copyWith(totalKurus: 4000);
      expect(edited.warning, isNull);
      expect(edited.rawName, 'DOMATES KG');
      expect(edited.totalKurus, 4000);
    });
  });

  group('checkReceipt', () {
    test('the design receipt adds up', () {
      final check = checkReceipt(
        designItems(),
        discountKurus: 0,
        printedTotalKurus: 38005,
      );
      expect(check.matches, isTrue);
      expect(receiptMismatchMessage(check), isNull);
    });

    test('a missing item is reported with the difference', () {
      final items = [...designItems()]..removeAt(0); // Ekmek ₺15,00 not read
      final check = checkReceipt(
        items,
        discountKurus: 0,
        printedTotalKurus: 38005,
      );
      expect(check.matches, isFalse);
      expect(check.differenceKurus, 1500);
      expect(
        receiptMismatchMessage(check),
        'Ürünlerin toplamı ₺365,05, fişteki toplam ₺380,05. ₺15,00 fark var. '
        'Eksik ya da yanlış okunan ürünü düzelt.',
      );
    });

    test('a receipt-wide discount is subtracted', () {
      final check = checkReceipt(
        designItems(),
        discountKurus: 2000,
        printedTotalKurus: 36005,
      );
      expect(check.matches, isTrue);

      final wrong = checkReceipt(
        designItems(),
        discountKurus: 2000,
        printedTotalKurus: 38005,
      );
      expect(wrong.differenceKurus, 2000);
      expect(receiptMismatchMessage(wrong), contains('(indirimle) ₺360,05'));
    });
  });

  group('allocateDiscount', () {
    test('parts add up to the discount exactly', () {
      final shares = allocateDiscount([
        1500,
        3850,
        4275,
        12990,
        8990,
        6400,
      ], 1001);
      expect(shares.fold(0, (s, x) => s + x), 1001);
      // Roughly proportional: the biggest item gets the biggest share.
      expect(shares[3], greaterThan(shares[0]));
    });

    test('leftover kuruş go to the largest remainders, ties to the first', () {
      expect(allocateDiscount([100, 100, 100], 100), [34, 33, 33]);
      expect(allocateDiscount([100, 200], 1), [0, 1]);
    });

    test('no discount, empty receipt, discount above total', () {
      expect(allocateDiscount([500, 700], 0), [0, 0]);
      expect(allocateDiscount([], 300), isEmpty);
      expect(allocateDiscount([0, 0], 300), [0, 0]);
      expect(allocateDiscount([500, 700], 5000), [500, 700]);
    });
  });

  group('splitReceipt', () {
    test('everything "Ben": one personal part, no shared part', () {
      final split = splitReceipt(designItems());
      expect(split.mineKurus, 38005);
      expect(split.mine!.itemCount, 6);
      // Most expensive item: Deterjan → Temizlik.
      expect(split.mine!.category, ExpenseCategory.temizlik);
      expect(split.shared, isNull);
    });

    test('the design split: Şampuan is mine, the rest shared', () {
      final items = [
        for (final i in designItems()) i.copyWith(shared: i.name != 'Şampuan'),
      ];
      final split = splitReceipt(items);
      expect(split.mineKurus, 8990); // "Benim payım: ₺89,90"
      expect(split.sharedKurus, 29015); // "Ortak: ₺290,15"
      expect(split.mine!.category, ExpenseCategory.kisiselBakim);
      expect(split.shared!.category, ExpenseCategory.temizlik);
      expect(split.shared!.itemCount, 5);
    });

    test('with a discount the two parts still add up to what was paid', () {
      final items = [
        for (final i in designItems()) i.copyWith(shared: i.name != 'Şampuan'),
      ];
      final split = splitReceipt(items, discountKurus: 1001);
      expect(split.mineKurus + split.sharedKurus, 38005 - 1001);
    });

    test('a ₺0 part is skipped; ties go to the earlier item', () {
      const items = [
        ScannedItem(
          name: 'Poşet',
          totalKurus: 0,
          category: ExpenseCategory.diger,
        ),
        ScannedItem(
          name: 'A',
          totalKurus: 500,
          category: ExpenseCategory.market,
        ),
        ScannedItem(
          name: 'B',
          totalKurus: 500,
          category: ExpenseCategory.temizlik,
        ),
      ];
      final split = splitReceipt([
        items[0].copyWith(shared: true),
        items[1],
        items[2],
      ]);
      expect(split.shared, isNull); // only the ₺0 Poşet was shared
      expect(split.mine!.category, ExpenseCategory.market);
    });
  });

  test('receiptItemRows: the p_items rows for save_receipt', () {
    final rows = receiptItemRows(designItems().sublist(3, 5));
    expect(rows, [
      {
        'position': 1,
        'name': 'Deterjan 3kg',
        'normalized_name': 'deterjan 3kg',
        'quantity': null,
        'total_kurus': 12990,
        'category_key': 'temizlik',
        'is_shared': false,
      },
      {
        'position': 2,
        'name': 'Şampuan',
        'normalized_name': 'sampuan',
        'quantity': null,
        'total_kurus': 8990,
        'category_key': 'kisiselBakim',
        'is_shared': false,
      },
    ]);
  });

  test('normalizeItemName folds Turkish letters and spaces', () {
    expect(normalizeItemName('Süt  1L '), 'sut 1l');
    expect(normalizeItemName('ŞAMPUAN'), 'sampuan');
    expect(normalizeItemName('IŞIK Çay Ğ'), 'isik cay g');
    expect(normalizeItemName("Yumurta 10'lu"), "yumurta 10'lu");
  });

  test('newUuidV4: version 4 format, different every time', () {
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final ids = {for (var i = 0; i < 200; i++) newUuidV4()};
    expect(ids, hasLength(200));
    expect(ids.every(pattern.hasMatch), isTrue);
  });
}
