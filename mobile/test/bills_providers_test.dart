import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/bills/data/bills_repository.dart'
    show onlyOwnerRecurringCode;
import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/groups/providers/groups_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late ProviderContainer container;

  // Offline: the fake backend holds the test user's mockup data.
  setUp(() async {
    backend = FakeBackend();
    container = backend.container();
    await FakeBackend.loaded(container);
  });
  tearDown(() => container.dispose());

  List<Expense> expenses() => container.read(loadedExpensesProvider);
  List<Bill> bills() => container.read(billsProvider).requireValue;
  int spent() => container.read(monthlySpentProvider);

  test('seed summary matches the mockup', () {
    final summary = container.read(billsSummaryProvider);
    expect(summary.fixedTotalKurus, 911500); // ₺9.115
    expect(summary.pendingKurus, 47500); // ₺475
  });

  test('seed rent is not duplicated and Home total stays ₺13.680', () {
    expect(expenses().where((e) => e.recurringId != null), hasLength(1));
    expect(spent(), 1368000);
  });

  test('markPaid adds exactly one fatura expense; undo reverts both', () async {
    final notifier = container.read(billsProvider.notifier);
    final before = expenses().length;

    await notifier.markPaid('bill-su');
    await notifier.markPaid('bill-su'); // a second tap must not add another

    expect(bills().firstWhere((b) => b.id == 'bill-su').isPaid, isTrue);
    expect(expenses(), hasLength(before + 1));

    final expense = expenses().firstWhere((e) => e.billId == 'bill-su');
    expect(expense.category, ExpenseCategory.fatura);
    expect(expense.title, 'Su faturası');
    expect(expense.amountKurus, 21000);
    expect(expenses().first.billId, 'bill-su'); // newest
    expect(spent(), 1368000 + 21000);
    expect(container.read(billsSummaryProvider).pendingKurus, 26500);
    // Saved in the "database" too.
    expect(
      backend.expenses.of(testUserId).where((e) => e.billId == 'bill-su'),
      hasLength(1),
    );

    await notifier.undoMarkPaid('bill-su');

    expect(bills().firstWhere((b) => b.id == 'bill-su').isPaid, isFalse);
    expect(expenses(), hasLength(before));
    expect(expenses().any((e) => e.billId == 'bill-su'), isFalse);
    expect(spent(), 1368000);
    expect(container.read(billsSummaryProvider).pendingKurus, 47500);
    expect(
      backend.expenses.of(testUserId).any((e) => e.billId == 'bill-su'),
      isFalse,
    );
  });

  test('a failed markPaid changes nothing and throws', () async {
    backend.bills.failNext = const SocketException('offline');

    await expectLater(
      container.read(billsProvider.notifier).markPaid('bill-su'),
      throwsA(isA<SocketException>()),
    );
    expect(bills().firstWhere((b) => b.id == 'bill-su').isPaid, isFalse);
    expect(expenses().any((e) => e.billId == 'bill-su'), isFalse);
  });

  test(
    'adding a recurring item whose day has passed creates one expense',
    () async {
      final before = expenses().length;

      await container
          .read(recurringExpensesProvider.notifier)
          .add(
            const RecurringExpense(
              id: '',
              title: 'Netflix',
              amountKurus: 19999,
              dayOfMonth: 1, // day 1 has always passed
              category: ExpenseCategory.eglence,
              owner: ExpenseOwner.me,
            ),
          );
      // expensesProvider reloads because it watches the recurring items.
      await container.read(expensesProvider.future);

      expect(expenses(), hasLength(before + 1));
      expect(expenses().where((e) => e.title == 'Netflix'), hasLength(1));
      // The seed rent was not generated again.
      expect(expenses().where((e) => e.recurringId == 'rent'), hasLength(1));
      expect(
        container.read(billsSummaryProvider).fixedTotalKurus,
        911500 + 19999,
      );
    },
  );

  test('rent is never added twice, even after reloading', () async {
    container.invalidate(expensesProvider);
    await container.read(expensesProvider.future);
    container.invalidate(expensesProvider);
    await container.read(expensesProvider.future);

    expect(
      backend.expenses.of(testUserId).where((e) => e.recurringId == 'rent'),
      hasLength(1),
    );
  });

  group('group bills', () {
    Bill groupBill() {
      final now = DateTime.now();
      return Bill(
        id: '',
        type: BillType.su,
        amountKurus: 30000,
        dueDate: DateTime(now.year, now.month, now.day),
        owner: ExpenseOwner.shared,
        groupId: 'group-kuzeykent',
      );
    }

    test('pay: a group expense, only my share counts; undo reverts', () async {
      final notifier = container.read(billsProvider.notifier);
      final pendingBefore = container.read(billsSummaryProvider).pendingKurus;
      await notifier.add(groupBill());
      final bill = bills().last;
      expect(bill.groupId, 'group-kuzeykent');
      // Pending counts my equal share (₺300 / 3).
      await container.read(myGroupsProvider.future);
      expect(
        container.read(billsSummaryProvider).pendingKurus,
        pendingBefore + 10000,
      );

      final spentBefore = spent();
      await notifier.markPaid(bill.id);
      await container.read(expensesProvider.future);
      expect(bills().last.paidBy, testUserId);
      expect(spent(), spentBefore + 10000);
      final row = expenses().firstWhere((e) => e.billId == bill.id);
      expect(row.groupId, 'group-kuzeykent');
      expect(row.myAmountKurus, 10000);
      // I paid ₺300 for three: the others owe me ₺200 more.
      expect(backend.groups.groups.first.nets[testUserId], 41500 + 20000);

      await notifier.undoMarkPaid(bill.id);
      await container.read(expensesProvider.future);
      expect(bills().last.isPaid, isFalse);
      expect(spent(), spentBefore);
      expect(backend.groups.groups.first.nets[testUserId], 41500);
    });

    test('another member paid it: my undo is refused', () async {
      final now = DateTime.now();
      final bill = Bill(
        id: 'bill-group',
        type: BillType.su,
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
      container.invalidate(billsProvider);
      await container.read(billsProvider.future);

      await expectLater(
        container.read(billsProvider.notifier).undoMarkPaid('bill-group'),
        throwsA(
          isA<PostgrestException>().having(
            (e) => e.message,
            'message',
            'only_payer_can_undo',
          ),
        ),
      );
      expect(bills().last.isPaid, isTrue);
      expect(backend.expenses.groupRows, hasLength(1));
    });

    test("a group I left: its bills aren't loaded", () async {
      await container.read(billsProvider.notifier).add(groupBill());
      expect(bills().where((b) => b.groupId != null), hasLength(1));

      backend.groups.groups.first.nets.updateAll((_, _) => 0);
      await backend.groups.leaveGroup('group-kuzeykent');
      container.invalidate(billsProvider);
      await container.read(billsProvider.future);

      expect(bills().where((b) => b.groupId != null), isEmpty);
    });
  });

  group('shared recurring items (group rent, 0012)', () {
    // Majed owns "Kuzeykent Evi" (with Ahmet and Yusuf) and is a member of
    // Elif's "Yurt · Oda 204". Day 1 is always due, so it's recorded at once.
    RecurringExpense rent({
      String groupId = 'group-kuzeykent',
      String payer = 'user-ahmet',
      int amount = 10000,
    }) => RecurringExpense(
      id: '',
      title: 'Kira',
      amountKurus: amount,
      dayOfMonth: 1,
      category: ExpenseCategory.kira,
      owner: ExpenseOwner.shared,
      groupId: groupId,
      payerId: payer,
    );

    RecurringExpensesNotifier items() =>
        container.read(recurringExpensesProvider.notifier);
    List<RecurringExpense> loaded() =>
        container.read(recurringExpensesProvider).requireValue;
    Iterable<FakeGroupExpense> recorded(String id) =>
        backend.expenses.groupRows.where((g) => g.expense.recurringId == id);

    Matcher refused() => throwsA(
      isA<PostgrestException>().having(
        (e) => e.message,
        'message',
        onlyOwnerRecurringCode,
      ),
    );

    test(
      'recorded once, paid by the payer, split; my share in totals',
      () async {
        await container.read(myGroupsProvider.future);
        final fixedBefore = container
            .read(billsSummaryProvider)
            .fixedTotalKurus;
        final spentBefore = spent();

        await items().add(rent());
        await container.read(expensesProvider.future);
        final id = loaded().last.id;

        // One group expense paid by Ahmet: 10000 / 3 → Ahmet 3334, others 3333.
        final row = recorded(id).single;
        expect(row.paidBy, 'user-ahmet');
        expect(row.shares, {
          testUserId: 3333,
          'user-ahmet': 3334,
          'user-yusuf': 3333,
        });
        expect(spent(), spentBefore + 3333);
        expect(
          container.read(billsSummaryProvider).fixedTotalKurus,
          fixedBefore + 3333,
        );

        // Another member opening the app (or me, again) records nothing new.
        expect(await backend.expenses.recordGroupRecurring(), 0);
        container.invalidate(expensesProvider);
        await container.read(expensesProvider.future);
        expect(recorded(id), hasLength(1));
        expect(spent(), spentBefore + 3333);
      },
    );

    test('as the payer my part includes the leftover kuruş', () async {
      await container.read(myGroupsProvider.future);
      final fixedBefore = container.read(billsSummaryProvider).fixedTotalKurus;
      await items().add(rent(payer: testUserId));
      expect(
        container.read(billsSummaryProvider).fixedTotalKurus,
        fixedBefore + 3334,
      );
    });

    test('split only among the members current when recorded', () async {
      final group = backend.groups.groups.first;
      final i = group.members.indexWhere((m) => m.userId == 'user-yusuf');
      group.members[i] = GroupMember(
        userId: 'user-yusuf',
        displayName: 'Yusuf',
        isOwner: false,
        leftAt: DateTime.now(),
      );

      await items().add(rent());
      await container.read(expensesProvider.future);

      expect(recorded(loaded().last.id).single.shares, {
        testUserId: 5000,
        'user-ahmet': 5000,
      });
    });

    test('the payer left: the item is not recorded', () async {
      final group = backend.groups.groups.first;
      // An item paid by Yusuf, then Yusuf leaves.
      backend.expenses.groupRecurring.add(
        RecurringExpense(
          id: 'recurring-yusuf',
          title: 'Kira',
          amountKurus: 10000,
          dayOfMonth: 1,
          category: ExpenseCategory.kira,
          owner: ExpenseOwner.shared,
          groupId: group.id,
          payerId: 'user-yusuf',
        ),
      );
      final i = group.members.indexWhere((m) => m.userId == 'user-yusuf');
      group.members[i] = GroupMember(
        userId: 'user-yusuf',
        displayName: 'Yusuf',
        isOwner: false,
        leftAt: DateTime.now(),
      );
      container.invalidate(recurringExpensesProvider);
      await container.read(expensesProvider.future);

      expect(backend.expenses.recordCalls, greaterThan(0));
      expect(recorded('recurring-yusuf'), isEmpty);
      // Nor can the owner keep that payer.
      await expectLater(
        items().edit(loaded().last.copyWith(amountKurus: 20000)),
        refused(),
      );
    });

    test('the owner changes the amount and payer, then stops it', () async {
      await items().add(rent(payer: 'user-ahmet'));
      await container.read(expensesProvider.future); // this month recorded
      final item = loaded().last;

      await items().edit(
        item.copyWith(amountKurus: 20000, payerId: 'user-yusuf'),
      );
      expect(loaded().last.amountKurus, 20000);
      expect(loaded().last.payerId, 'user-yusuf');
      expect(backend.expenses.groupRecurring.single.payerId, 'user-yusuf');

      await items().stop(item.id);
      expect(loaded().where((r) => r.isShared), isEmpty);
      expect(backend.expenses.groupRecurring, isEmpty);
      // What was already recorded this month stays.
      expect(recorded(item.id), hasLength(1));
    });

    test('a member (not the owner) cannot add, edit or stop', () async {
      // Elif owns the Yurt group; Majed is only a member.
      await expectLater(
        items().add(rent(groupId: 'group-yurt', payer: testUserId)),
        refused(),
      );
      backend.expenses.groupRecurring.add(
        RecurringExpense(
          id: 'recurring-yurt',
          title: 'Yurt aidatı',
          amountKurus: 50000,
          dayOfMonth: 1,
          category: ExpenseCategory.kira,
          owner: ExpenseOwner.shared,
          groupId: 'group-yurt',
          payerId: 'user-elif',
        ),
      );
      container.invalidate(recurringExpensesProvider);
      await container.read(expensesProvider.future);
      final item = loaded().firstWhere((r) => r.id == 'recurring-yurt');

      await expectLater(
        items().edit(item.copyWith(amountKurus: 1, payerId: testUserId)),
        refused(),
      );
      await expectLater(items().stop(item.id), refused());
      expect(loaded().firstWhere((r) => r.id == item.id).amountKurus, 50000);
      expect(backend.expenses.groupRecurring.single.payerId, 'user-elif');
    });
  });
}
