import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/bill_duplicates.dart';
import 'package:mobile/features/scan/data/bill_draft.dart';
import 'package:mobile/features/scan/data/scan_answer.dart';
import 'package:mobile/features/scan/data/scan_error.dart';
import 'package:mobile/features/scan/data/scan_switch.dart';
import 'package:mobile/features/scan/data/scanned_bill.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

Bill _bill({
  String id = 'b1',
  BillType type = BillType.elektrik,
  int amount = 41230,
  String? company = 'CK Enerji',
  DateTime? period,
}) => Bill(
  id: id,
  type: type,
  amountKurus: amount,
  dueDate: DateTime(2026, 11, 28),
  owner: ExpenseOwner.me,
  company: company,
  periodMonth: period ?? DateTime(2026, 11),
);

void main() {
  group('parseScanDocument', () {
    test('a bill answer becomes a ScannedBill', () {
      final answer = parseScanDocument({
        'status': 'ok',
        'document_type': 'bill',
        'bill': {
          'bill_type': 'telefon',
          'company': 'Turkcell',
          'amount_kurus': 19990,
          'due_date': '2026-11-28',
          'period_month': '2026-11-01',
        },
        'warnings': <String>[],
        'model': 'm',
      });
      final bill = (answer as BillAnswer).bill;
      expect(bill.type, BillType.telefon);
      expect(bill.company, 'Turkcell');
      expect(bill.amountKurus, 19990);
      expect(bill.dueDate, DateTime(2026, 11, 28));
      expect(bill.periodMonth, DateTime(2026, 11));
    });

    test('missing fields stay null; an unknown type is Diğer', () {
      final answer = parseScanDocument({
        'status': 'ok',
        'document_type': 'bill',
        'bill': {
          'bill_type': 'gsm',
          'company': null,
          'amount_kurus': null,
          'due_date': null,
          'period_month': null,
        },
        'warnings': ['amount_missing', 'due_date_missing'],
      });
      final bill = (answer as BillAnswer).bill;
      expect(bill.type, BillType.diger);
      expect(bill.company, isNull);
      expect(bill.amountKurus, isNull);
      expect(bill.dueDate, isNull);
      expect(bill.periodMonth, isNull);
    });

    test('unknown / not_receipt is a rejected receipt answer', () {
      final answer = parseScanDocument({
        'status': 'not_receipt',
        'document_type': 'unknown',
        'model': 'm',
      });
      expect((answer as ReceiptAnswer).receipt.status, ScanStatus.notReceipt);
    });

    test('a bad bill answer is a failed scan', () {
      expect(
        () => parseScanDocument({
          'status': 'ok',
          'document_type': 'bill',
          'bill': {'bill_type': 'su', 'amount_kurus': -5},
        }),
        throwsA(isA<ScanException>()),
      );
    });
  });

  group('findDuplicateBill', () {
    test('same type, company (any case / spaces), period and amount', () {
      final saved = _bill(company: 'CK  ENERJİ');
      expect(findDuplicateBill([saved], _bill(id: 'new')), same(saved));
    });

    test('a different amount, period, type or company is not a duplicate', () {
      final saved = _bill();
      for (final other in [
        _bill(id: 'n', amount: 41231),
        _bill(id: 'n', period: DateTime(2026, 12)),
        _bill(id: 'n', type: BillType.su),
        _bill(id: 'n', company: 'Enerjisa'),
        _bill(id: 'n', company: null),
      ]) {
        expect(findDuplicateBill([saved], other), isNull);
      }
    });

    test('the bill itself (same id, a retried save) is not a duplicate', () {
      final saved = _bill();
      expect(findDuplicateBill([saved], _bill()), isNull);
    });

    test('billSummary lists what is known', () {
      expect(
        billSummary(_bill()),
        'Elektrik · CK Enerji · Kasım 2026 · ₺412,30',
      );
      expect(
        billSummary(
          Bill(
            id: 'm',
            type: BillType.su,
            amountKurus: 9000,
            dueDate: DateTime(2026, 11, 1),
            owner: ExpenseOwner.me,
          ),
        ),
        'Su · ₺90,00',
      );
    });
  });

  group('BillDraft', () {
    test('Kaydet waits for an amount and a due date', () {
      var draft = BillDraft.fromScan(const ScannedBill(type: BillType.su));
      expect(draft.blockReason, 'Ödenecek tutarı gir.');
      draft = draft.withAmount(9000);
      expect(draft.blockReason, 'Son ödeme tarihini seç.');
      draft = draft.withDueDate(DateTime(2026, 11, 28, 15));
      expect(draft.blockReason, isNull);
      expect(draft.edited, isTrue);
      expect(draft.dueDate, DateTime(2026, 11, 28));
    });

    test('toBill keeps the photo, company, period and group', () {
      final draft = BillDraft.fromScan(
        ScannedBill(
          type: BillType.internet,
          company: 'Türknet',
          amountKurus: 39900,
          dueDate: DateTime(2026, 12, 5),
          periodMonth: DateTime(2026, 11),
        ),
      ).withCompany('  ');
      final bill = draft.toBill(
        id: 'id-1',
        imagePath: 'user/photo.jpg',
        groupId: 'g1',
      );
      expect(bill.id, 'id-1');
      expect(bill.company, isNull); // cleared by the user
      expect(bill.imagePath, 'user/photo.jpg');
      expect(bill.groupId, 'g1');
      expect(bill.owner, ExpenseOwner.shared);
      expect(bill.periodMonth, DateTime(2026, 11));
    });
  });

  group('switching type', () {
    test('a receipt as a bill: shop → company, paid → amount, type Diğer', () {
      final bill = billFromReceipt(
        const ScannedReceipt(
          status: ScanStatus.ok,
          merchant: 'İSKİ',
          totalKurus: 12000,
          discountKurus: 500,
          items: [
            ScannedItem(
              name: 'Su',
              totalKurus: 12500,
              category: ExpenseCategory.fatura,
            ),
          ],
        ),
      );
      expect(bill.type, BillType.diger);
      expect(bill.company, 'İSKİ');
      expect(bill.amountKurus, 12000);
      expect(bill.dueDate, isNull);
    });

    test('a bill as a receipt: one Fatura item with the amount', () {
      final receipt = receiptFromBill(
        const ScannedBill(
          type: BillType.elektrik,
          company: 'CK Enerji',
          amountKurus: 41230,
        ),
      );
      expect(receipt.merchant, 'CK Enerji');
      expect(receipt.items.single.name, 'Elektrik faturası');
      expect(receipt.items.single.category, ExpenseCategory.fatura);
      expect(receipt.items.single.totalKurus, 41230);
      expect(receipt.totalKurus, 41230);
    });

    test('without an amount the item is highlighted (₺0)', () {
      final receipt = receiptFromBill(const ScannedBill(type: BillType.su));
      expect(receipt.merchant, 'Su faturası');
      expect(receipt.items.single.warning, ScanWarning.priceMissing);
    });
  });
}
