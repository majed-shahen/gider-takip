import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/presentation/bills_screen.dart';
import 'package:mobile/features/scan/data/scanned_bill.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/presentation/bill_result_screen.dart';
import 'package:mobile/features/scan/presentation/scan_result_screen.dart';
import 'package:mobile/features/scan/presentation/scan_screen.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

/// A valid 1×1 PNG (the "photo").
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// An electricity bill as the function returns it: due in 8 days.
ScannedBill _ckBill({DateTime? dueDate, bool noDueDate = false}) {
  final now = DateTime.now();
  return ScannedBill(
    type: BillType.elektrik,
    company: 'CK Enerji',
    amountKurus: 41230,
    dueDate: noDueDate
        ? null
        : dueDate ?? DateTime(now.year, now.month, now.day + 8),
    periodMonth: DateTime(2026, 11),
  );
}

/// Home → Fiş tara → a photo is read as [bill] (or [receipt]).
Future<FakeBackend> _scan(
  WidgetTester tester, {
  ScannedBill? bill,
  ScannedReceipt? receipt,
  FakeBackend? backend,
}) async {
  backend = await pumpApp(tester, backend: backend);
  await tester.tap(find.text('Fiş tara'));
  await tester.pumpAndSettle();

  backend.receipts.nextBill = bill;
  if (receipt != null) backend.receipts.nextAnswer = receipt;
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(ScanScreen)),
  ).read(scanControllerProvider.notifier);
  await tester.runAsync(() => controller.scanPhoto(_png, 'png'));
  await tester.pumpAndSettle();
  return backend;
}

/// The scan ran inside runAsync, so Fiş tara's "await push(review)"
/// resumes on real time: let it run.
Future<void> _afterClose(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _saveButton() => find.widgetWithText(FilledButton, 'Kaydet');

bool _canSave(WidgetTester tester) =>
    tester.widget<FilledButton>(_saveButton()).onPressed != null;

List<Bill> _myBills(FakeBackend backend) => backend.bills
    .billsOf(testUserId)
    .where((b) => b.imagePath != null)
    .toList();

void main() {
  testWidgets('a bill opens "Faturayı kontrol et" and is saved unpaid', (
    tester,
  ) async {
    final backend = await _scan(tester, bill: _ckBill());

    expect(find.byType(BillResultScreen), findsOneWidget);
    expect(find.text('Faturayı kontrol et'), findsOneWidget);
    expect(
      find.text('AI faturayı okudu. Kontrol edip düzelt.'),
      findsOneWidget,
    );
    expect(find.text('CK Enerji'), findsOneWidget);
    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(find.byTooltip('Faturanın fotoğrafı'), findsOneWidget);

    await _tapVisible(tester, _saveButton());
    await _afterClose(tester);

    // Faturalar opens with the new bill.
    expect(find.byType(BillsScreen), findsOneWidget);
    expect(find.text('Fatura kaydedildi · Elektrik · ₺412,30'), findsOneWidget);
    expect(find.text('Elektrik · CK Enerji'), findsOneWidget);

    final saved = _myBills(backend).single;
    expect(saved.type, BillType.elektrik);
    expect(saved.amountKurus, 41230);
    expect(saved.isPaid, isFalse);
    expect(saved.groupId, isNull);
    expect(saved.company, 'CK Enerji');
    expect(saved.periodMonth, DateTime(2026, 11));
    // The photo is kept as proof (not deleted).
    expect(backend.receipts.photos, contains(saved.imagePath));
    expect(backend.receipts.deleted, isEmpty);
    // Nothing was saved as a receipt.
    expect(backend.receipts.saved, isEmpty);
  });

  testWidgets('Ortak ev + a group saves a group bill', (tester) async {
    final backend = await _scan(tester, bill: _ckBill());

    await _tapVisible(tester, find.text('Ortak Ev'));
    // Two groups: Kaydet waits for one to be picked.
    expect(find.text('Ortak fatura için bir grup seç.'), findsOneWidget);
    expect(_canSave(tester), isFalse);
    await _tapVisible(tester, find.text('Kuzeykent Evi'));
    await _tapVisible(tester, _saveButton());
    await _afterClose(tester);

    final bill = backend.bills.groupBills.singleWhere(
      (b) => b.company == 'CK Enerji',
    );
    expect(bill.groupId, 'group-kuzeykent');
    expect(bill.isPaid, isFalse);
    expect(_myBills(backend), isEmpty);
  });

  testWidgets('a missing due date blocks Kaydet until one is picked', (
    tester,
  ) async {
    final backend = await _scan(tester, bill: _ckBill(noDueDate: true));

    expect(
      find.text('Son ödeme tarihi okunamadı. Kaydetmeden önce tarihi seç.'),
      findsOneWidget,
    );
    expect(find.text('Son ödeme tarihini seç.'), findsOneWidget);
    expect(_canSave(tester), isFalse);

    await _tapVisible(tester, find.widgetWithText(TextField, 'Tarih seç'));
    await tester.tap(find.text('Tamam')); // date picker: today
    await tester.pumpAndSettle();

    expect(_canSave(tester), isTrue);
    await _tapVisible(tester, _saveButton());
    await _afterClose(tester);

    final now = DateTime.now();
    expect(
      _myBills(backend).single.dueDate,
      DateTime(now.year, now.month, now.day),
    );
  });

  testWidgets('"Fiş mi?" reviews the bill as a receipt; "Fatura mı?" back', (
    tester,
  ) async {
    final backend = await _scan(tester, bill: _ckBill());
    final photo = backend.receipts.photos.single;

    await _tapVisible(tester, find.text('Fiş mi? Fiş olarak kontrol et'));
    expect(find.byType(ScanResultScreen), findsOneWidget);
    expect(find.text('Fişi kontrol et'), findsOneWidget);
    expect(find.text('Elektrik faturası · ₺412,30'), findsOneWidget);

    await _tapVisible(tester, find.text('Fatura mı? Fatura olarak kontrol et'));
    expect(find.byType(BillResultScreen), findsOneWidget);
    // The values came back (type Diğer: the receipt didn't know it).
    expect(find.text('CK Enerji'), findsOneWidget);

    // Same photo the whole time, never deleted, and only one scan.
    expect(backend.receipts.photos, {photo});
    expect(backend.receipts.deleted, isEmpty);
    expect(backend.receipts.scanned, hasLength(1));
  });

  testWidgets('a receipt the AI read can be saved as a bill', (tester) async {
    final backend = await _scan(
      tester,
      receipt: const ScannedReceipt(
        status: ScanStatus.ok,
        merchant: 'İGDAŞ',
        totalKurus: 25000,
        items: [
          ScannedItem(
            name: 'Doğalgaz',
            totalKurus: 25000,
            category: ExpenseCategory.fatura,
          ),
        ],
      ),
    );
    expect(find.byType(ScanResultScreen), findsOneWidget);

    await _tapVisible(tester, find.text('Fatura mı? Fatura olarak kontrol et'));
    expect(find.byType(BillResultScreen), findsOneWidget);
    await _tapVisible(tester, find.text('Doğal gaz'));
    // No due date on a receipt: the user picks it.
    await _tapVisible(tester, find.widgetWithText(TextField, 'Tarih seç'));
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, _saveButton());
    await _afterClose(tester);

    final bill = _myBills(backend).single;
    expect(bill.type, BillType.dogalgaz);
    expect(bill.company, 'İGDAŞ');
    expect(bill.amountKurus, 25000);
    expect(backend.receipts.saved, isEmpty);
  });

  group('the same bill scanned twice', () {
    Future<FakeBackend> withSavedBill() async {
      final backend = FakeBackend();
      backend.bills
          .billsOf(testUserId)
          .add(
            Bill(
              id: 'bill-ck-old',
              type: BillType.elektrik,
              amountKurus: 41230,
              dueDate: DateTime(2026, 11, 28),
              owner: ExpenseOwner.me,
              company: 'CK ENERJİ',
              periodMonth: DateTime(2026, 11),
            ),
          );
      return backend;
    }

    testWidgets('warns; Vazgeç saves nothing', (tester) async {
      final backend = await _scan(
        tester,
        bill: _ckBill(),
        backend: await withSavedBill(),
      );
      final before = backend.bills.billsOf(testUserId).length;

      await _tapVisible(tester, _saveButton());

      expect(find.text('Bu fatura zaten kayıtlı'), findsOneWidget);
      expect(
        find.textContaining('Elektrik · CK ENERJİ · Kasım 2026 · ₺412,30'),
        findsOneWidget,
      );
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(find.byType(BillResultScreen), findsOneWidget);
      expect(backend.bills.billsOf(testUserId), hasLength(before));
    });

    testWidgets('"Yine de kaydet" saves a second one', (tester) async {
      final backend = await _scan(
        tester,
        bill: _ckBill(),
        backend: await withSavedBill(),
      );
      final before = backend.bills.billsOf(testUserId).length;

      await _tapVisible(tester, _saveButton());
      await tester.tap(find.text('Yine de kaydet'));
      await tester.pumpAndSettle();
      await _afterClose(tester);

      expect(find.byType(BillsScreen), findsOneWidget);
      expect(backend.bills.billsOf(testUserId), hasLength(before + 1));
    });

    testWidgets('another month is not a duplicate', (tester) async {
      await _scan(
        tester,
        bill: ScannedBill(
          type: BillType.elektrik,
          company: 'CK Enerji',
          amountKurus: 41230,
          dueDate: DateTime.now().add(const Duration(days: 8)),
          periodMonth: DateTime(2026, 12),
        ),
        backend: await withSavedBill(),
      );

      await _tapVisible(tester, _saveButton());
      await _afterClose(tester);

      expect(find.text('Bu fatura zaten kayıtlı'), findsNothing);
      expect(find.byType(BillsScreen), findsOneWidget);
    });
  });

  testWidgets('neither receipt nor bill: the Turkish message, photo deleted', (
    tester,
  ) async {
    final backend = await _scan(
      tester,
      receipt: const ScannedReceipt(status: ScanStatus.notReceipt),
    );

    expect(find.byType(ScanScreen), findsOneWidget);
    expect(
      find.text('Bu bir fiş ya da fatura gibi görünmüyor.'),
      findsOneWidget,
    );
    expect(backend.receipts.photos, isEmpty);
  });

  testWidgets('back without saving deletes the photo', (tester) async {
    final backend = await _scan(tester, bill: _ckBill());
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    await _afterClose(tester);

    expect(find.byType(ScanScreen), findsOneWidget);
    expect(backend.receipts.photos, isEmpty);
    expect(backend.receipts.deleted, hasLength(1));
  });

  testWidgets('a bill over ₺20.000 asks first', (tester) async {
    final now = DateTime.now();
    final backend = await _scan(
      tester,
      bill: ScannedBill(
        type: BillType.elektrik,
        company: 'CK Enerji',
        amountKurus: 4123000,
        dueDate: DateTime(now.year, now.month, now.day + 8),
        periodMonth: DateTime(2026, 11),
      ),
    );
    await _tapVisible(tester, _saveButton());
    expect(find.text('Tutarı kontrol et'), findsOneWidget);
    await tester.tap(find.text('Düzelt'));
    await tester.pumpAndSettle();
    expect(find.byType(BillResultScreen), findsOneWidget);
    expect(_myBills(backend), isEmpty);

    await _tapVisible(tester, _saveButton());
    await tester.tap(find.widgetWithText(TextButton, 'Kaydet'));
    await tester.pumpAndSettle();
    await _afterClose(tester);
    expect(_myBills(backend).single.amountKurus, 4123000);
  });
}
