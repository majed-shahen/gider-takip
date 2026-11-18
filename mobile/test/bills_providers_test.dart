import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';

import 'helpers/fake_backend.dart';

void main() {
  late ProviderContainer container;

  // Offline auth/profile, so nothing reaches Supabase.
  setUp(() => container = FakeBackend().container());
  tearDown(() => container.dispose());

  List<Expense> expenses() => container.read(expensesProvider);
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

  test('markPaid adds exactly one fatura expense; undo reverts both', () {
    final bills = container.read(billsProvider.notifier);
    final before = expenses().length;

    bills.markPaid('bill-su');
    bills.markPaid('bill-su'); // a second tap must not add another

    final su = container
        .read(billsProvider)
        .firstWhere((b) => b.id == 'bill-su');
    expect(su.isPaid, isTrue);
    expect(expenses(), hasLength(before + 1));

    final expense = expenses().firstWhere((e) => e.billId == 'bill-su');
    expect(expense.category, ExpenseCategory.fatura);
    expect(expense.title, 'Su faturası');
    expect(expense.amountKurus, 21000);
    expect(expenses().first.billId, 'bill-su'); // newest
    expect(spent(), 1368000 + 21000);
    expect(container.read(billsSummaryProvider).pendingKurus, 26500);

    bills.undoMarkPaid('bill-su');

    expect(
      container.read(billsProvider).firstWhere((b) => b.id == 'bill-su').isPaid,
      isFalse,
    );
    expect(expenses(), hasLength(before));
    expect(expenses().any((e) => e.billId == 'bill-su'), isFalse);
    expect(spent(), 1368000);
    expect(container.read(billsSummaryProvider).pendingKurus, 47500);
  });

  test('adding a recurring item whose day has passed creates one expense', () {
    final before = expenses().length;

    container
        .read(recurringExpensesProvider.notifier)
        .add(
          const RecurringExpense(
            id: 'netflix',
            title: 'Netflix',
            amountKurus: 19999,
            dayOfMonth: 1, // day 1 has always passed
            category: ExpenseCategory.eglence,
            owner: ExpenseOwner.me,
          ),
        );

    expect(expenses(), hasLength(before + 1));
    expect(expenses().where((e) => e.recurringId == 'netflix'), hasLength(1));
    // The seed rent was not generated again.
    expect(expenses().where((e) => e.recurringId == 'rent'), hasLength(1));
    expect(
      container.read(billsSummaryProvider).fixedTotalKurus,
      911500 + 19999,
    );
  });
}
