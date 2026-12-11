import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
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
}
