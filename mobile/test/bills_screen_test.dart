import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';
import 'package:mobile/core/widgets/expense_list_tile.dart';
import 'package:mobile/features/groups/data/group.dart';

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
    for (final name in ['Elektrik', 'Su', 'İnternet', 'Doğal gaz']) {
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

  testWidgets('"Geri al" has a ✕, goes after 5 s and when leaving Faturalar', (
    tester,
  ) async {
    Future<void> pay(String bill) async {
      await tester.tap(find.text(bill));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ödendi olarak işaretle'));
      await tester.pumpAndSettle();
    }

    await openBills(tester);
    await pay('Su');
    expect(find.text('Geri al'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Geri al'), findsNothing);

    // Back to Ana Sayfa: it doesn't follow.
    await pay('İnternet');
    expect(find.text('Geri al'), findsOneWidget);
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Geri al'), findsNothing);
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
      await tapVisible(tester, find.text('Ortak Ev'));

      Finder saveButton() => find.widgetWithText(FilledButton, 'Kaydet');
      expect(find.text('Hangi grup?'), findsOneWidget);
      expect(tester.widget<FilledButton>(saveButton()).enabled, isFalse);
      await tapVisible(tester, find.text('Kuzeykent Evi'));
      expect(
        find.text('Kuzeykent Evi · 3 kişi · ödendiğinde eşit bölünür'),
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
  });

  group('shared recurring items (group rent)', () {
    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    RecurringExpense item({
      String id = 'recurring-kira',
      String groupId = 'group-kuzeykent',
      String payer = 'user-ahmet',
    }) => RecurringExpense(
      id: id,
      title: 'Kira',
      amountKurus: 900000,
      dayOfMonth: 1,
      category: ExpenseCategory.kira,
      owner: ExpenseOwner.shared,
      groupId: groupId,
      payerId: payer,
    );

    Future<void> openNewRecurring(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Fatura ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tekrarlanan gider'));
      await tester.pumpAndSettle();
    }

    testWidgets('the owner adds rent paid by Ahmet; it is recorded', (
      tester,
    ) async {
      final backend = await openBills(tester);
      await openNewRecurring(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Örn. Ev kirası'),
        'Kira',
      );
      await enterAmount(tester, '300');
      await tapVisible(tester, find.text('Ortak Ev'));

      // Majed owns only Kuzeykent Evi, so it's chosen by itself; he pays
      // by default.
      expect(find.text('Kim ödüyor?'), findsOneWidget);
      expect(
        find.text('Kuzeykent Evi · 3 kişi · Sen ödersin, eşit bölünür'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Ahmet'));
      expect(
        find.text('Kuzeykent Evi · 3 kişi · Ahmet öder, eşit bölünür'),
        findsOneWidget,
      );
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Kaydet'));

      final saved = backend.expenses.groupRecurring.single;
      expect(saved.groupId, 'group-kuzeykent');
      expect(saved.payerId, 'user-ahmet');
      expect(
        find.text("Her ayın 1'i · Ortak · Kuzeykent Evi · Ahmet öder"),
        findsOneWidget,
      );
      // Day 1 has come: this month's expense, paid by Ahmet.
      final row = backend.expenses.groupRows.single;
      expect(row.paidBy, 'user-ahmet');
      expect(row.expense.recurringId, saved.id);
    });

    testWidgets('only the group owner can add one', (tester) async {
      final backend = FakeBackend();
      // Make Ahmet the owner of Kuzeykent Evi: Majed owns no group now.
      final members = backend.groups.groups.first.members;
      for (final (i, m) in [...members].indexed) {
        members[i] = GroupMember(
          userId: m.userId,
          displayName: m.displayName,
          isOwner: m.userId == 'user-ahmet',
        );
      }
      await openBills(tester, backend: backend);
      await openNewRecurring(tester);

      const hint =
          'Ortak tekrarlanan gideri yalnızca grup kurucusu ekleyebilir.';
      await tester.ensureVisible(find.text(hint));
      expect(find.text(hint), findsOneWidget);
      await tapVisible(tester, find.text('Ortak Ev'));
      expect(find.text('Kim ödüyor?'), findsNothing);
    });

    testWidgets('the owner changes the payer, then stops it', (tester) async {
      final backend = FakeBackend();
      backend.expenses.groupRecurring.add(item());
      await openBills(tester, backend: backend);

      await tapVisible(tester, find.text('Kira'));
      expect(
        find.text('Ahmet öder · 3 kişiye bölünür · payın ₺3.000,00'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Yusuf'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Kaydet'));
      expect(backend.expenses.groupRecurring.single.payerId, 'user-yusuf');
      expect(find.textContaining('Kuzeykent Evi · Yusuf öder'), findsOneWidget);

      await tapVisible(tester, find.text('Kira'));
      await tapVisible(tester, find.widgetWithText(TextButton, 'Durdur'));
      expect(find.text('Kira durdurulsun mu?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Durdur').last);
      await tester.pumpAndSettle();
      expect(backend.expenses.groupRecurring, isEmpty);
      expect(find.text('Kira'), findsNothing);
    });

    testWidgets('a member sees it read-only; a payer who left is shown', (
      tester,
    ) async {
      final backend = FakeBackend();
      // Elif's group: Majed is a member, not the owner.
      backend.expenses.groupRecurring
        ..add(item(groupId: 'group-yurt', payer: 'user-elif'))
        ..add(item(id: 'recurring-left', payer: 'user-gone'));
      await openBills(tester, backend: backend);

      expect(find.text('Ödeyen gruptan ayrıldı'), findsOneWidget);
      await tapVisible(
        tester,
        find.text("Her ayın 1'i · Ortak · Yurt · Oda 204 · Elif öder"),
      );
      expect(
        find.text('Yalnızca grup kurucusu değiştirebilir.'),
        findsOneWidget,
      );
      expect(find.text('Kim ödüyor?'), findsNothing);
      expect(find.text('Durdur'), findsNothing);
    });
  });
}
