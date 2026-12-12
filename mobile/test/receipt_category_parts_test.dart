import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/models/receipt_category_parts.dart';

CategoryItem _item(ExpenseCategory category, int totalKurus) =>
    (category: category, totalKurus: totalKurus);

void main() {
  const market = ExpenseCategory.market;
  const temizlik = ExpenseCategory.temizlik;
  const kisisel = ExpenseCategory.kisiselBakim;

  Map<ExpenseCategory, int> parts(
    List<CategoryItem> items, {
    required int expense,
    int? mine,
    ExpenseCategory fallback = market,
  }) => receiptCategoryParts(
    items,
    expenseKurus: expense,
    myKurus: mine ?? expense,
    fallback: fallback,
  );

  test('each item counts under its own category', () {
    expect(
      parts([
        _item(market, 3850),
        _item(temizlik, 12990),
        _item(kisisel, 5000),
      ], expense: 21840),
      {market: 3850, temizlik: 12990, kisisel: 5000},
    );
  });

  test('the discount comes off the largest category only', () {
    // rls_check: Market 100 + 50, Temizlik 80, discount 30.
    expect(
      parts([
        _item(market, 10000),
        _item(market, 5000),
        _item(temizlik, 8000),
      ], expense: 20000),
      {market: 12000, temizlik: 8000},
    );
  });

  test('a discount bigger than the largest category moves on', () {
    // rls_check: Market 30, Temizlik 20, discount 40 → Market 0, Temizlik 10.
    expect(parts([_item(market, 3000), _item(temizlik, 2000)], expense: 1000), {
      temizlik: 1000,
    });
  });

  test('a tie goes to the category key that sorts first', () {
    // "market" < "temizlik": Market is "largest" and takes the discount.
    expect(parts([_item(temizlik, 5000), _item(market, 5000)], expense: 9000), {
      market: 4000,
      temizlik: 5000,
    });
  });

  test('Ortak: my share per category, leftover kuruş to the largest', () {
    // rls_check: Market 60,00 + Temizlik 40,01, discount 0,01 → ₺100 group
    // expense; my share ₺50 → Market 30,00, Temizlik 20,00.
    expect(
      parts(
        [_item(market, 6000), _item(temizlik, 4001)],
        expense: 10000,
        mine: 5000,
      ),
      {market: 3000, temizlik: 2000},
    );
    // Three ways: ₺100 → my 33,33 share (I'm not the payer).
    final third = parts(
      [_item(market, 6000), _item(temizlik, 4000)],
      expense: 10000,
      mine: 3333,
    );
    expect(third, {market: 2000, temizlik: 1333});
    expect(third.values.fold(0, (a, b) => a + b), 3333);
  });

  test('no items (old or non-receipt expense): one category, in full', () {
    expect(parts([], expense: 4500, fallback: kisisel), {kisisel: 4500});
    // Items that total 0 can't be split either.
    expect(parts([_item(market, 0)], expense: 700, fallback: temizlik), {
      temizlik: 700,
    });
  });

  test('the parts always add up to my amount', () {
    final result = parts(
      [_item(market, 999), _item(temizlik, 501), _item(kisisel, 333)],
      expense: 1700,
      mine: 567,
    );
    expect(result.values.fold(0, (a, b) => a + b), 567);
  });
}
