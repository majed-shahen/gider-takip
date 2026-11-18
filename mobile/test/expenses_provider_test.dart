import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';

import 'helpers/fake_backend.dart';

Expense _expense(String id, DateTime date) => Expense(
  id: id,
  title: id,
  amountKurus: 1000,
  category: ExpenseCategory.market,
  date: date,
  owner: ExpenseOwner.me,
  source: ExpenseSource.manual,
);

void main() {
  late ProviderContainer container;

  // Offline auth/profile, so nothing reaches Supabase.
  setUp(() => container = FakeBackend().container());
  tearDown(() => container.dispose());

  test('seed data totals ₺13.680', () {
    final total = container
        .read(expensesProvider)
        .fold(0, (sum, e) => sum + e.amountKurus);
    expect(total, 1368000);
  });

  test('add puts a new expense for today first', () {
    final now = DateTime.now();
    container
        .read(expensesProvider.notifier)
        .add(_expense('new', DateTime(now.year, now.month, now.day)));

    expect(container.read(expensesProvider).first.id, 'new');
  });

  test('add keeps the list ordered by date, newest first', () {
    final notifier = container.read(expensesProvider.notifier);
    final oldest = container.read(expensesProvider).last.date;

    // Older than every seed expense: goes to the end.
    notifier.add(_expense('old', oldest.subtract(const Duration(days: 1))));

    final list = container.read(expensesProvider);
    expect(list.last.id, 'old');
    for (var i = 1; i < list.length; i++) {
      expect(list[i].date.isAfter(list[i - 1].date), isFalse);
    }
  });
}
