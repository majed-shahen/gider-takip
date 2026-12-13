import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/budget/data/budget_progress.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/expenses/data/expense_actions.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';

import 'helpers/fake_backend.dart';

Expense _expense(String title, DateTime date) => Expense(
  id: '',
  title: title,
  amountKurus: 1000,
  category: ExpenseCategory.market,
  date: date,
  owner: ExpenseOwner.me,
  source: ExpenseSource.manual,
);

void main() {
  late FakeBackend backend;
  late ProviderContainer container;

  setUp(() async {
    backend = FakeBackend();
    container = backend.container();
    await FakeBackend.loaded(container);
  });
  tearDown(() => container.dispose());

  List<Expense> list() => container.read(loadedExpensesProvider);

  test('seed data totals ₺13.680', () {
    expect(list().fold(0, (sum, e) => sum + e.amountKurus), 1368000);
  });

  test('add saves, gets a database id and comes first for today', () async {
    final now = DateTime.now();
    await container
        .read(expensesProvider.notifier)
        .add(_expense('Yeni', DateTime(now.year, now.month, now.day)));

    expect(list().first.title, 'Yeni');
    expect(list().first.id, isNotEmpty);
    expect(
      backend.expenses.of(testUserId).any((e) => e.title == 'Yeni'),
      isTrue,
    );
  });

  test('add keeps the list ordered by date, newest first', () async {
    final oldest = list().last.date;

    // Older than every seed expense: goes to the end.
    await container
        .read(expensesProvider.notifier)
        .add(_expense('Eski', oldest.subtract(const Duration(days: 1))));

    expect(list().last.title, 'Eski');
    for (var i = 1; i < list().length; i++) {
      expect(list()[i].date.isAfter(list()[i - 1].date), isFalse);
    }
  });

  test('a failed add throws and changes nothing', () async {
    final before = list().length;
    backend.expenses.failNext = const SocketException('offline');

    await expectLater(
      container
          .read(expensesProvider.notifier)
          .add(_expense('Yeni', DateTime.now())),
      throwsA(isA<SocketException>()),
    );
    expect(list(), hasLength(before));
  });

  test('delete removes it from the database and the list', () async {
    final first = list().firstWhere(canUndoDelete);
    await container.read(expensesProvider.notifier).delete(first);

    expect(list().any((e) => e.id == first.id), isFalse);
    expect(
      backend.expenses.of(testUserId).any((e) => e.id == first.id),
      isFalse,
    );
  });

  test('a failed load is an error state, and a reload recovers', () async {
    backend.expenses.failNext = const SocketException('offline');
    container.invalidate(expensesProvider);
    await expectLater(
      container.read(expensesProvider.future),
      throwsA(isA<SocketException>()),
    );
    expect(container.read(expensesProvider).hasError, isTrue);

    container.invalidate(expensesProvider);
    await container.read(expensesProvider.future);
    expect(list(), isNotEmpty);
  });

  group('group expenses (my share)', () {
    int spent() => container.read(monthlySpentProvider);
    int marketSpent() => budgetFor(
      container.read(budgetProgressProvider),
      ExpenseCategory.market,
    )!.spentKurus;

    test(
      'adding one counts only my share in the month and the budget',
      () async {
        final spentBefore = spent();
        final marketBefore = marketSpent();
        final now = DateTime.now();

        await container
            .read(expensesProvider.notifier)
            .addGroupExpense(
              'group-kuzeykent',
              Expense(
                id: '',
                title: 'Temizlik',
                amountKurus: 64000,
                category: ExpenseCategory.market,
                date: DateTime(now.year, now.month, now.day),
                owner: ExpenseOwner.shared,
                source: ExpenseSource.manual,
              ),
            );

        final saved = list().first;
        expect(saved.title, 'Temizlik');
        expect(saved.groupId, 'group-kuzeykent');
        expect(saved.amountKurus, 64000);
        // 3 members: 21333 each, the leftover kuruş to me (the payer).
        expect(saved.myAmountKurus, 21334);
        expect(spent(), spentBefore + 21334);
        expect(marketSpent(), marketBefore + 21334);

        final shares = backend.expenses.groupRows.single.shares;
        expect(shares, {
          testUserId: 21334,
          'user-ahmet': 21333,
          'user-yusuf': 21333,
        });
        // I paid ₺640 and owe ₺213,34: the others owe me ₺426,66 more.
        final group = backend.groups.groups.first;
        expect(group.nets[testUserId], 41500 + 42666);
        expect(group.nets['user-ahmet'], -27500 - 21333);
      },
    );

    test("another member's expense loads with my share", () async {
      final now = DateTime.now();
      await backend.expenses.addGroupExpense(
        'user-ahmet',
        'group-kuzeykent',
        Expense(
          id: '',
          title: 'Su',
          amountKurus: 30000,
          category: ExpenseCategory.market,
          date: now,
          owner: ExpenseOwner.shared,
          source: ExpenseSource.manual,
        ),
      );
      final spentBefore = spent();
      container.invalidate(expensesProvider);
      await container.read(expensesProvider.future);

      final su = list().firstWhere((e) => e.title == 'Su');
      expect(su.myAmountKurus, 10000);
      expect(list().first, su); // newest first
      expect(spent(), spentBefore + 10000);
    });

    test("a group I left: its expenses aren't loaded any more", () async {
      final now = DateTime.now();
      await container
          .read(expensesProvider.notifier)
          .addGroupExpense(
            'group-yurt',
            Expense(
              id: '',
              title: 'Çay',
              amountKurus: 5000,
              category: ExpenseCategory.market,
              date: now,
              owner: ExpenseOwner.shared,
              source: ExpenseSource.manual,
            ),
          );
      expect(list().any((e) => e.title == 'Çay'), isTrue);

      // Settle (Elif pays me back what I paid for her), then leave.
      final yurt = backend.groups.groups[1];
      yurt.nets.updateAll((_, _) => 0);
      await backend.groups.leaveGroup('group-yurt');
      container.invalidate(expensesProvider);
      await container.read(expensesProvider.future);

      expect(list().any((e) => e.title == 'Çay'), isFalse);
    });

    test('mergeNewestFirst keeps both lists newest first', () {
      Expense at(String title, int day) =>
          _expense(title, DateTime(2026, 11, day));
      final merged = mergeNewestFirst(
        [at('a20', 20), at('a10', 10), at('a5', 5)],
        [at('b15', 15), at('b10', 10), at('b1', 1)],
      );
      expect(
        [for (final e in merged) e.title],
        ['a20', 'b15', 'a10', 'b10', 'a5', 'b1'],
      );
    });
  });
}
