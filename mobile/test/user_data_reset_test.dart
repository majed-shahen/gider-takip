import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/profile/providers/profile_providers.dart';

void main() {
  late ProviderContainer container;

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  AuthNotifier auth() => container.read(authProvider.notifier);

  Future<void> signIn(String email) =>
      auth().signIn(email: email, password: 'secret1');

  /// Changes every kind of user data away from the seed.
  void changeEverything() {
    container.read(monthlyIncomeProvider.notifier).set(2500000);
    container.read(bankReadingEnabledProvider.notifier).set(true);
    container
        .read(budgetLimitsProvider.notifier)
        .remove(ExpenseCategory.market);
    container.read(billsProvider.notifier).markPaid('bill-su');
    container
        .read(expensesProvider.notifier)
        .add(
          Expense(
            id: 'extra',
            title: 'Extra',
            amountKurus: 1000,
            category: ExpenseCategory.market,
            date: DateTime.now(),
            owner: ExpenseOwner.me,
            source: ExpenseSource.manual,
          ),
        );
  }

  void expectSeed() {
    expect(container.read(monthlyIncomeProvider), 2200000);
    expect(container.read(bankReadingEnabledProvider), isFalse);
    expect(container.read(budgetLimitsProvider), hasLength(4));
    expect(container.read(billsSummaryProvider).pendingKurus, 47500);
    expect(container.read(monthlySpentProvider), 1368000);
    expect(
      container.read(expensesProvider).any((e) => e.id == 'extra'),
      isFalse,
    );
  }

  test('signing out and in again resets every data provider', () async {
    await signIn('majed@example.com');
    changeEverything();
    expect(container.read(monthlyIncomeProvider), 2500000);

    auth().signOut();
    await signIn('majed@example.com');

    expectSeed();
  });

  test('a different user does not see the previous user\'s data', () async {
    await signIn('majed@example.com');
    changeEverything();

    await signIn('ayse@example.com');

    expectSeed();
  });

  test('editing the display name does not reset anything', () async {
    await signIn('majed@example.com');
    changeEverything();

    auth().updateDisplayName('Majed Shahen');

    expect(container.read(authProvider)!.displayName, 'Majed Shahen');
    expect(container.read(monthlyIncomeProvider), 2500000);
    expect(container.read(bankReadingEnabledProvider), isTrue);
    expect(container.read(budgetLimitsProvider), hasLength(3));
    expect(
      container.read(expensesProvider).any((e) => e.id == 'extra'),
      isTrue,
    );
  });
}
