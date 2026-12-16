import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/models/receipt_category_parts.dart';
import 'package:mobile/features/groups/data/equal_split.dart';
import 'package:mobile/features/scan/data/receipt_math.dart';
import 'package:mobile/features/scan/data/saved_receipt.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

/// Task 38. The receipt of rls_check.sql 13l (same numbers as 0019):
/// A pays; Şampuan for B, Pizza for A + B, Deterjan Ortak (A, B, C),
/// Ekmek Ben; ₺3 discount.
const a = 'A', b = 'B', c = 'C';
const members = [a, b, c];

final items = [
  const ScannedItem(
    name: 'Şampuan',
    totalKurus: 4000,
    category: ExpenseCategory.kisiselBakim,
    shared: true,
    sharedWith: [b],
  ),
  const ScannedItem(
    name: 'Pizza',
    totalKurus: 3001,
    category: ExpenseCategory.yemeIcme,
    shared: true,
    sharedWith: [a, b],
  ),
  const ScannedItem(
    name: 'Deterjan',
    totalKurus: 3000,
    category: ExpenseCategory.temizlik,
    shared: true,
  ),
  const ScannedItem(
    name: 'Ekmek',
    totalKurus: 1000,
    category: ExpenseCategory.market,
  ),
];

/// My parts of the group expense's items, as expenseFromRow builds them.
Map<ExpenseCategory, int> budgetOf(String me, int share) {
  final expense = Expense(
    id: 'e',
    title: 'TEST',
    amountKurus: 9728,
    category: ExpenseCategory.kisiselBakim,
    date: DateTime(2020, 3, 15),
    owner: ExpenseOwner.shared,
    source: ExpenseSource.receipt,
    shareKurus: share,
    receiptItemsAreMine: true,
    receiptItems: [
      for (final i in items)
        if (i.shared)
          (
            category: i.category,
            totalKurus: myItemPart(
              totalKurus: i.totalKurus,
              people: i.sharedWith ?? members,
              myId: me,
              iPaid: me == a,
            ),
          ),
    ],
  );
  return expense.categoryParts;
}

void main() {
  test('Ben amount unchanged; group shares per item, discount spread', () {
    expect(splitReceipt(items, discountKurus: 300).mineKurus, 973);
    final shares = customReceiptShares(
      items,
      discountKurus: 300,
      payerId: a,
      memberIds: members,
    );
    expect(shares, {a: 2434, b: 6322, c: 972});
    expect(shares.values.reduce((x, y) => x + y), 9728);
  });

  test('a member on no item owes 0; leftover kuruş go to the payer', () {
    final shares = customReceiptShares(
      [
        const ScannedItem(
          name: 'Pizza',
          totalKurus: 1001,
          category: ExpenseCategory.yemeIcme,
          shared: true,
          sharedWith: [b, c],
        ),
      ],
      discountKurus: 0,
      payerId: a,
      memberIds: members,
    );
    expect(shares, {a: 1, b: 500, c: 500});
  });

  test('peopleSplit: equal between the picked, leftover to the payer', () {
    expect(peopleSplit(1001, [a, b], a), {a: 501, b: 500});
    expect(peopleSplit(1001, [b, c], a), {a: 1, b: 500, c: 500});
  });

  test('budget counts only the items I am on (same as the view)', () {
    expect(budgetOf(b, 6322), {
      ExpenseCategory.kisiselBakim: 3822,
      ExpenseCategory.yemeIcme: 1500,
      ExpenseCategory.temizlik: 1000,
    });
    expect(budgetOf(c, 972), {ExpenseCategory.temizlik: 972});
    expect(budgetOf(a, 2434), {
      ExpenseCategory.yemeIcme: 1434,
      ExpenseCategory.temizlik: 1000,
    });
  });

  test('item labels: Ben, Ortak, names', () {
    String label(ScannedItem i) => itemOwnerLabel(
      i,
      groupMemberIds: {a, b, c},
      me: a,
      nameOf: (id) => {b: 'Muhammed', c: 'Ahmed'}[id]!,
    );
    expect(label(items[3]), 'Sen');
    expect(label(items[2]), 'Ortak');
    expect(label(items[2].withShared(true, people: members)), 'Ortak');
    expect(label(items[0]), 'Muhammed');
    expect(label(items[1]), 'Sen, Muhammed');
  });

  // Task 44: the receipt of rls_check.sql 13b (same numbers as 0023):
  // A scans, B paid. Peynir is B's own ("Ben"), Deterjan Ortak, Kalem A's.
  group('another member paid (task 44)', () {
    final paidByB = [
      const ScannedItem(
        name: 'Peynir',
        totalKurus: 3000,
        category: ExpenseCategory.market,
      ),
      const ScannedItem(
        name: 'Deterjan',
        totalKurus: 3001,
        category: ExpenseCategory.temizlik,
        shared: true,
      ),
      const ScannedItem(
        name: 'Kalem',
        totalKurus: 1000,
        category: ExpenseCategory.diger,
        shared: true,
        sharedWith: [a],
      ),
    ];

    test('a "Ben" item becomes the payer\'s own; others stay', () {
      final mapped = itemsForPayer(paidByB, b);
      expect(mapped[0].shared, isTrue);
      expect(mapped[0].sharedWith, [b]);
      expect(mapped[1].sharedWith, isNull);
      expect(mapped[2].sharedWith, [a]);
    });

    test('per-person totals match save_receipt (leftover to the payer)', () {
      final totals = receiptPersonTotals(
        itemsForPayer(paidByB, b),
        discountKurus: 0,
        payerId: b,
        memberIds: members,
      );
      expect(totals, {a: 2000, b: 4001, c: 1000});
      // Nothing is personal: it all goes to the group expense.
      expect(
        splitReceipt(itemsForPayer(paidByB, b), discountKurus: 0).mineKurus,
        0,
      );
    });

    test('a discount is spread over everyone and still adds up', () {
      final totals = receiptPersonTotals(
        itemsForPayer(paidByB, b),
        discountKurus: 701,
        payerId: b,
        memberIds: members,
      );
      expect(totals.values.fold(0, (x, y) => x + y), 7001 - 701);
    });
  });
}
