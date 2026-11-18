import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/profile/providers/profile_providers.dart';

import 'helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late ProviderContainer container;

  setUp(() {
    backend = FakeBackend(signedIn: false);
    container = backend.container();
  });
  tearDown(() => container.dispose());

  AuthNotifier auth() => container.read(authProvider.notifier);

  Future<void> signIn([String email = testEmail]) =>
      auth().signIn(email: email, password: testPassword);

  /// Waits for the profile of the current session to load.
  Future<void> profileLoaded() => container.read(profileProvider.future);

  /// Changes every kind of in-memory user data away from the seed.
  void changeInMemoryData() {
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

  void expectInMemorySeed() {
    expect(container.read(bankReadingEnabledProvider), isFalse);
    expect(container.read(budgetLimitsProvider), hasLength(4));
    expect(container.read(billsSummaryProvider).pendingKurus, 47500);
    expect(container.read(monthlySpentProvider), 1368000);
    expect(
      container.read(expensesProvider).any((e) => e.id == 'extra'),
      isFalse,
    );
  }

  test('signing out and in again resets the in-memory data', () async {
    await signIn();
    changeInMemoryData();

    await auth().signOut();
    expect(container.read(authProvider), isNull);
    await signIn();

    expectInMemorySeed();
  });

  test('a different user does not see the previous user\'s data', () async {
    await auth().signUp(
      name: 'Ayşe',
      email: 'ayse@example.com',
      password: 'secret1',
    );
    await profileLoaded();
    expect(container.read(displayNameProvider), 'Ayşe');
    expect(container.read(monthlyIncomeProvider), 0); // new account
    changeInMemoryData();

    await auth().signOut();
    await signIn();
    await profileLoaded();

    expectInMemorySeed();
    expect(container.read(displayNameProvider), 'Majed');
    expect(container.read(monthlyIncomeProvider), 2200000);
  });

  test(
    'name and income are saved in the profile and survive sign-out',
    () async {
      await signIn();
      await profileLoaded();

      expect(
        await container
            .read(profileProvider.notifier)
            .updateMonthlyIncome(2500000),
        isTrue,
      );
      expect(backend.profiles.rows[testUserId]!.monthlyIncomeKurus, 2500000);

      await auth().signOut();
      await signIn();
      await profileLoaded();
      expect(container.read(monthlyIncomeProvider), 2500000);
    },
  );

  test('editing the name does not reset anything', () async {
    await signIn();
    await profileLoaded();
    changeInMemoryData();

    await container
        .read(profileProvider.notifier)
        .updateDisplayName(' Majed Shahen ');

    expect(container.read(displayNameProvider), 'Majed Shahen');
    expect(backend.profiles.rows[testUserId]!.displayName, 'Majed Shahen');
    expect(container.read(bankReadingEnabledProvider), isTrue);
    expect(container.read(budgetLimitsProvider), hasLength(3));
    expect(
      container.read(expensesProvider).any((e) => e.id == 'extra'),
      isTrue,
    );
  });

  test('a failed profile save changes nothing', () async {
    await signIn();
    await profileLoaded();
    backend.profiles.failWrites = true;

    expect(
      await container.read(profileProvider.notifier).updateDisplayName('X'),
      isFalse,
    );
    expect(container.read(displayNameProvider), 'Majed');
  });

  test('a token refresh (same user again) keeps the data', () async {
    await signIn();
    changeInMemoryData();

    // Supabase repeats the signed-in user on token refresh.
    await signIn();

    expect(container.read(budgetLimitsProvider), hasLength(3));
  });

  test('a stored session starts signed in', () {
    final restored = FakeBackend(); // signedIn: true
    final c = restored.container();
    addTearDown(c.dispose);

    expect(c.read(authProvider)?.id, testUserId);
  });
}
