import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';
import 'package:mobile/core/widgets/expense_list_tile.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Home → "Faturalar" quick action.
  Future<FakeBackend> openBills(
    WidgetTester tester, {
    FakeBackend? backend,
  }) async {
    backend = await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Faturalar'));
    await tester.pumpAndSettle();
    return backend;
  }

  testWidgets('shows the summary, rent and bills from the mockup', (
    tester,
  ) async {
    await openBills(tester);

    expect(find.text('₺9.115'), findsOneWidget);
    expect(find.text('₺475'), findsOneWidget);
    expect(find.text('Ev kirası'), findsOneWidget);
    expect(find.text("Her ayın 1'i · Ortak"), findsOneWidget);
    for (final name in ['Elektrik', 'Su', 'İnternet', 'Doğalgaz']) {
      expect(find.text(name), findsOneWidget);
    }
    // Rent, Elektrik and Doğalgaz are paid.
    expect(find.text('Ödendi'), findsNWidgets(3));
  });

  testWidgets('marking Su paid updates Bekleyen; "Geri al" reverts it', (
    tester,
  ) async {
    await openBills(tester);

    await tester.tap(find.text('Su'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ödendi olarak işaretle'));
    await tester.pumpAndSettle();

    expect(find.text('₺265'), findsWidgets); // Bekleyen = İnternet only
    expect(find.text('Ödendi'), findsNWidgets(4));
    expect(find.text('Geri al'), findsOneWidget);

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();

    expect(find.text('₺475'), findsOneWidget);
    expect(find.text('Ödendi'), findsNWidgets(3));
  });

  testWidgets('a paid bill appears on Home', (tester) async {
    await openBills(tester);

    await tester.tap(find.text('İnternet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ödendi olarak işaretle'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();

    expect(find.text('İnternet faturası'), findsOneWidget);
    // With the İnternet icon (wifi), like on Faturalar.
    expect(
      find.descendant(
        of: find.widgetWithText(ExpenseListTile, 'İnternet faturası'),
        matching: find.byIcon(BillType.internet.icon),
      ),
      findsOneWidget,
    );
    expect(find.text('-₺265,00'), findsOneWidget);
    // ₺22.000 − ₺13.680 − ₺265 = ₺8.055,00
    expect(find.text('₺8.055,00'), findsOneWidget);
  });

  testWidgets('"+" adds a bill', (tester) async {
    await openBills(tester);

    await tester.tap(find.byTooltip('Fatura ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni ekle'), findsOneWidget);

    Finder saveButton() => find.widgetWithText(FilledButton, 'Kaydet');
    expect(tester.widget<FilledButton>(saveButton()).enabled, isFalse);

    await tester.tap(find.text('Diğer'));
    await enterAmount(tester, '120');
    await tester.pump();
    expect(tester.widget<FilledButton>(saveButton()).enabled, isTrue);

    await tester.ensureVisible(saveButton());
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(find.text('Diğer'), findsOneWidget);
    expect(find.text('₺120'), findsOneWidget);
    // Due today and unpaid → pending grows by ₺120.
    expect(find.text('₺595'), findsOneWidget);
  });

  testWidgets('the reminder switch is saved in the profile', (tester) async {
    final backend = await openBills(tester);

    bool switchValue() => tester.widget<Switch>(find.byType(Switch)).value;
    expect(switchValue(), isTrue);

    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(switchValue(), isFalse);
    expect(backend.profiles.rows[testUserId]!.billRemindersEnabled, isFalse);
  });

  testWidgets('a failed switch save shows a SnackBar and keeps it on', (
    tester,
  ) async {
    final backend = await openBills(tester);
    backend.profiles.failWrites = true;

    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text(saveErrorMessage), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(backend.profiles.rows[testUserId]!.billRemindersEnabled, isTrue);
  });

  group('group bills', () {
    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('"+" adds one for a group; paying splits it, I count ₺100', (
      tester,
    ) async {
      final backend = await openBills(tester);
      await tester.tap(find.byTooltip('Fatura ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Diğer'));
      await enterAmount(tester, '300');
      await tapVisible(tester, find.text('Ortak ev'));

      Finder saveButton() => find.widgetWithText(FilledButton, 'Kaydet');
      expect(find.text('Hangi grup?'), findsOneWidget);
      expect(tester.widget<FilledButton>(saveButton()).enabled, isFalse);
      await tapVisible(tester, find.text('Kuzeykent Evi'));
      expect(
        find.text('Kuzeykent Evi · 3 kişi · ödeyen kişi eşit böler'),
        findsOneWidget,
      );
      await tapVisible(tester, saveButton());

      expect(backend.bills.groupBills.single.groupId, 'group-kuzeykent');
      expect(find.textContaining('· Ortak · Kuzeykent Evi'), findsOneWidget);
      // Pending: ₺475 + my share of ₺300 between 3 = ₺575.
      expect(find.text('₺575'), findsOneWidget);

      await tapVisible(tester, find.text('Diğer'));
      expect(
        find.text('Kuzeykent Evi · 3 kişiye bölünür · payın ₺100,00'),
        findsOneWidget,
      );
      await tester.tap(find.text('Ödendi olarak işaretle'));
      await tester.pumpAndSettle();

      final paid = backend.expenses.groupRows.single;
      expect(paid.expense.billId, backend.bills.groupBills.single.id);
      expect(paid.shares[testUserId], 10000);
      expect(backend.bills.groupBills.single.paidBy, testUserId);
      expect(find.text('₺475'), findsOneWidget);

      // I paid it, so I can undo it.
      await tester.tap(find.text('Geri al'));
      await tester.pumpAndSettle();
      expect(backend.expenses.groupRows, isEmpty);
      expect(backend.bills.groupBills.single.isPaid, isFalse);
      expect(find.text('₺575'), findsOneWidget);
    });

    testWidgets('paid by another member: "Ahmet ödedi", nothing to tap', (
      tester,
    ) async {
      final backend = FakeBackend();
      final now = DateTime.now();
      final bill = Bill(
        id: 'bill-group-su',
        type: BillType.diger,
        amountKurus: 30000,
        dueDate: DateTime(now.year, now.month, now.day),
        owner: ExpenseOwner.shared,
        groupId: 'group-kuzeykent',
      );
      await backend.expenses.addGroupExpense(
        'user-ahmet',
        'group-kuzeykent',
        expenseForPaidBill(bill, now, id: ''),
      );
      backend.bills.groupBills.add(
        bill.copyWith(paidAt: now, paidBy: 'user-ahmet'),
      );
      await openBills(tester, backend: backend);

      expect(find.text('Ahmet ödedi'), findsOneWidget);
      await tapVisible(tester, find.text('Diğer'));
      expect(find.text('Ödendi olarak işaretle'), findsNothing);
    });

    testWidgets('a recurring item stays personal for now', (tester) async {
      await openBills(tester);
      await tester.tap(find.byTooltip('Fatura ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Her ay tekrarlanan'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.text('Ortak tekrarlanan giderler yakında.'),
      );
      expect(find.text('Ortak tekrarlanan giderler yakında.'), findsOneWidget);
    });
  });
}
