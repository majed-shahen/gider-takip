import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/bills_repository.dart';
import 'package:mobile/features/expenses/data/expense_repository.dart';

void main() {
  group('expenseFromRow (public.expenses → Expense)', () {
    Map<String, dynamic> row({
      String? key = 'market',
      String? groupId,
      String? billType,
    }) => {
      'id': '1b2c',
      'title': 'ŞOK Market',
      'amount_kurus': 18340,
      'spent_at': '2026-11-17T21:00:00+00:00', // 18 Nov 00:00 in Istanbul
      'note': null,
      'badge': 'ŞOK',
      'source': 'receipt',
      'group_id': groupId,
      'bill_id': billType == null ? null : 'b1',
      'recurring_id': null,
      'categories': key == null ? null : {'key': key},
      // Embedded bills(type): null when the expense has no bill.
      'bills': billType == null ? null : {'type': billType},
    };

    test('maps every column', () {
      final e = expenseFromRow(row());
      expect(e.id, '1b2c');
      expect(e.title, 'ŞOK Market');
      expect(e.amountKurus, 18340);
      expect(e.category, ExpenseCategory.market);
      expect(e.source, ExpenseSource.receipt);
      expect(e.badge, 'ŞOK');
      expect(e.owner, ExpenseOwner.me);
      expect(e.date, DateTime.parse('2026-11-17T21:00:00Z').toLocal());
    });

    test('unknown or missing category key → Diğer', () {
      expect(
        expenseFromRow(row(key: 'evcilHayvan')).category, // e.g. a custom one
        ExpenseCategory.diger,
      );
      expect(expenseFromRow(row(key: null)).category, ExpenseCategory.diger);
      // Seeded in 0006 and known since receipt scanning.
      expect(
        expenseFromRow(row(key: 'sebzeMeyve')).category,
        ExpenseCategory.sebzeMeyve,
      );
    });

    test('a paid bill brings its type; other expenses have none', () {
      final paid = expenseFromRow(row(key: 'fatura', billType: 'dogalgaz'));
      expect(paid.billId, 'b1');
      expect(paid.billType, BillType.dogalgaz);
      expect(expenseFromRow(row()).billType, isNull);
      // A type this app version doesn't know: no bill icon, not a crash.
      expect(expenseFromRow(row(billType: 'yeniTur')).billType, isNull);
    });

    test('a group expense is shared', () {
      expect(expenseFromRow(row(groupId: 'g1')).owner, ExpenseOwner.shared);
    });

    test('a group expense brings my share; it is what it costs me', () {
      final e = expenseFromRow({
        ...row(groupId: 'g1'),
        'amount_kurus': 64000,
        // Embedded expense_shares!inner(share_kurus), filtered to my row.
        'expense_shares': [
          {'share_kurus': 21334},
        ],
      });
      expect(e.groupId, 'g1');
      expect(e.amountKurus, 64000);
      expect(e.shareKurus, 21334);
      expect(e.myAmountKurus, 21334);

      final personal = expenseFromRow(row());
      expect(personal.groupId, isNull);
      expect(personal.shareKurus, isNull);
      expect(personal.myAmountKurus, 18340);
    });
  });

  group('expenseToRow (Expense → insert)', () {
    test('local day is sent as its exact instant, personal', () {
      final day = DateTime(2026, 11, 18);
      final r = expenseToRow(
        Expense(
          id: '',
          title: 'Kafe',
          amountKurus: 9500,
          category: ExpenseCategory.yemeIcme,
          date: day,
          owner: ExpenseOwner.me,
          source: ExpenseSource.manual,
        ),
        userId: 'u1',
        categoryId: 'c1',
      );
      expect(r['user_id'], 'u1');
      expect(r['category_id'], 'c1');
      expect(r['amount_kurus'], 9500);
      expect(r['source'], 'manual');
      expect(DateTime.parse(r['spent_at']! as String).toLocal(), day);
      expect(r.containsKey('group_id'), isFalse); // always personal for now
      expect(r['recurring_month'], isNull);
    });

    test('a recurring expense gets the 1st of its month', () {
      final r = expenseToRow(
        Expense(
          id: '',
          title: 'Kira',
          amountKurus: 750000,
          category: ExpenseCategory.kira,
          date: DateTime(2026, 2, 28),
          owner: ExpenseOwner.me,
          source: ExpenseSource.manual,
          recurringId: 'r1',
        ),
        userId: 'u1',
        categoryId: 'c1',
      );
      expect(r['recurring_id'], 'r1');
      expect(r['recurring_month'], '2026-02-01');
    });
  });

  test('billFromRow and dateOnlyString', () {
    final bill = billFromRow({
      'id': 'b1',
      'type': 'dogalgaz',
      'amount_kurus': 50000,
      'due_date': '2026-11-20',
      'paid_at': null,
      'group_id': null,
    });
    expect(bill.type, BillType.dogalgaz);
    expect(bill.dueDate, DateTime(2026, 11, 20));
    expect(bill.isPaid, isFalse);
    expect(dateOnlyString(DateTime(2026, 3, 5)), '2026-03-05');
  });

  test('error messages: network vs other', () {
    expect(
      loadErrorMessageFor(const SocketException('x')),
      networkErrorMessage,
    );
    expect(loadErrorMessageFor(TimeoutException('x')), networkErrorMessage);
    // How Supabase's database client reports a missing connection.
    expect(
      saveErrorMessageFor(
        Exception('ClientException with SocketException: Failed host lookup'),
      ),
      networkErrorMessage,
    );
    expect(loadErrorMessageFor(StateError('x')), loadErrorMessage);
    expect(saveErrorMessageFor(StateError('x')), saveErrorMessage);
  });

  group('receipt items with the expense (task 30)', () {
    Map<String, dynamic> item(String key, int total, {required bool shared}) =>
        {
          'total_kurus': total,
          'is_shared': shared,
          'categories': {'key': key},
        };

    Map<String, dynamic> receiptRow({String? groupId, int? share}) => {
      'id': 'e1',
      'title': 'Migros',
      'amount_kurus': groupId == null ? 3743 : 13597,
      'spent_at': '2026-11-17T10:00:00+00:00',
      'note': null,
      'badge': 'MİGR',
      'source': 'receipt',
      'group_id': groupId,
      'bill_id': null,
      'recurring_id': null,
      'receipt_id': 'r1',
      'categories': {'key': groupId == null ? 'market' : 'temizlik'},
      'bills': null,
      'receipts': {
        'receipt_items': [
          item('market', 3850, shared: false),
          item('temizlik', 12990, shared: true),
          item('market', 1000, shared: true),
        ],
      },
      if (share != null)
        'expense_shares': [
          {'share_kurus': share},
        ],
    };

    test('a personal expense takes only the "Ben" items', () {
      final e = expenseFromRow(receiptRow());
      expect(e.receiptId, 'r1');
      expect(e.receiptItems, [
        (category: ExpenseCategory.market, totalKurus: 3850),
      ]);
      expect(e.categoryParts, {ExpenseCategory.market: 3743});
    });

    test('a group expense takes the "Ortak" items, split by my share', () {
      final e = expenseFromRow(receiptRow(groupId: 'g1', share: 6798));
      expect(e.receiptItems, hasLength(2));
      final parts = e.categoryParts;
      expect(parts.values.fold(0, (a, b) => a + b), 6798);
      // Temizlik 12990 is the largest and takes the 393 discount: 12597
      // and 1000 for the group; my 6798 → 6298 + 499 rounded down, the
      // leftover 1 to Temizlik.
      expect(parts, {
        ExpenseCategory.temizlik: 6299,
        ExpenseCategory.market: 499,
      });
    });

    test('an expense without a receipt counts under its own category', () {
      final e = expenseFromRow({
        ...receiptRow(),
        'source': 'manual',
        'receipt_id': null,
        'receipts': null,
      });
      expect(e.receiptItems, isEmpty);
      expect(e.categoryParts, {ExpenseCategory.market: 3743});
    });
  });
}
