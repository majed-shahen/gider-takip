import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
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

  test('remove deletes it from the database and the list', () async {
    final first = list().first;
    await container.read(expensesProvider.notifier).remove(first.id);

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
}
