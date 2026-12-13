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
import 'helpers/sample_budget_limits.dart';

void main() {
  late FakeBackend backend;
  late ProviderContainer container;

  setUp(() {
    backend = FakeBackend(signedIn: false);
    container = backend.container();
  });
  tearDown(() => container.dispose());

  AuthNotifier auth() => container.read(authProvider.notifier);

  /// Signs in and waits until expenses, bills and the profile are loaded.
  Future<void> signIn([String email = testEmail]) async {
    await auth().signIn(email: email, password: testPassword);
    await FakeBackend.loaded(container);
    await container.read(profileProvider.future);
  }

  bool hasExtra() =>
      container.read(loadedExpensesProvider).any((e) => e.title == 'Extra');

  /// Changes saved data: the bank switch, a budget limit, a paid bill and
  /// an expense.
  Future<void> changeData() async {
    await container.read(profileProvider.notifier).setBankReading(true);
    await container
        .read(budgetLimitsProvider.notifier)
        .remove(sampleBudgetLimits.first);
    await container.read(billsProvider.notifier).markPaid('bill-su');
    await container
        .read(expensesProvider.notifier)
        .add(
          Expense(
            id: '',
            title: 'Extra',
            amountKurus: 1000,
            category: ExpenseCategory.market,
            date: DateTime.now(),
            owner: ExpenseOwner.me,
            source: ExpenseSource.manual,
          ),
        );
  }

  test('signing out and in again: all saved data stays', () async {
    await signIn();
    await changeData();

    await auth().signOut();
    expect(container.read(authProvider), isNull);
    expect(await container.read(budgetLimitsProvider.future), isEmpty);
    await signIn();

    expect(hasExtra(), isTrue);
    expect(container.read(billsSummaryProvider).pendingKurus, 47500 - 21000);
    expect(container.read(bankReadingEnabledProvider), isTrue);
    expect(container.read(loadedBudgetLimitsProvider), hasLength(3));
    expect(backend.profiles.rows[testUserId]!.bankReadingEnabled, isTrue);
    expect(backend.budget.of(testUserId), hasLength(3));
  });

  test('a new user starts with no expenses, bills, rent or limits', () async {
    await auth().signUp(
      name: 'Ayşe',
      email: 'ayse@example.com',
      password: 'secret1',
    );
    await FakeBackend.loaded(container);
    await container.read(profileProvider.future);

    expect(container.read(displayNameProvider), 'Ayşe');
    expect(container.read(monthlyIncomeProvider), 0);
    expect(container.read(loadedExpensesProvider), isEmpty);
    expect(container.read(billsProvider).requireValue, isEmpty);
    expect(container.read(recurringExpensesProvider).requireValue, isEmpty);
    expect(container.read(monthlySpentProvider), 0);
    expect(container.read(loadedBudgetLimitsProvider), isEmpty);
    expect(container.read(budgetProgressProvider), isEmpty);
    // Database defaults.
    expect(container.read(bankReadingEnabledProvider), isFalse);
    expect(container.read(billRemindersProvider), isTrue);
  });

  test('a different user does not see the previous user\'s data', () async {
    await signIn();
    await changeData();
    await auth().signOut();

    await auth().signUp(
      name: 'Ayşe',
      email: 'ayse@example.com',
      password: 'secret1',
    );
    await FakeBackend.loaded(container);
    await container.read(profileProvider.future);
    expect(hasExtra(), isFalse);
    expect(container.read(monthlySpentProvider), 0);
    expect(container.read(loadedBudgetLimitsProvider), isEmpty);
    expect(container.read(bankReadingEnabledProvider), isFalse);

    // And Majed's data is untouched.
    await auth().signOut();
    await signIn();
    expect(hasExtra(), isTrue);
    expect(container.read(displayNameProvider), 'Majed');
  });

  test(
    'name and income are saved in the profile and survive sign-out',
    () async {
      await signIn();

      expect(
        await container
            .read(profileProvider.notifier)
            .updateMonthlyIncome(2500000),
        isTrue,
      );
      expect(backend.profiles.rows[testUserId]!.monthlyIncomeKurus, 2500000);

      await auth().signOut();
      await signIn();
      expect(container.read(monthlyIncomeProvider), 2500000);
    },
  );

  test('editing the name does not reset anything', () async {
    await signIn();
    await changeData();

    await container
        .read(profileProvider.notifier)
        .updateDisplayName(' Majed Shahen ');

    expect(container.read(displayNameProvider), 'Majed Shahen');
    expect(backend.profiles.rows[testUserId]!.displayName, 'Majed Shahen');
    expect(container.read(bankReadingEnabledProvider), isTrue);
    expect(container.read(loadedBudgetLimitsProvider), hasLength(3));
    expect(hasExtra(), isTrue);
  });

  test('a failed limit save changes nothing', () async {
    await signIn();
    backend.budget.failNext = StateError('offline');

    await expectLater(
      container
          .read(budgetLimitsProvider.notifier)
          .remove(sampleBudgetLimits.first),
      throwsStateError,
    );
    expect(container.read(loadedBudgetLimitsProvider), hasLength(4));
    expect(backend.budget.of(testUserId), hasLength(4));
  });

  test('a failed switch save changes nothing', () async {
    await signIn();
    backend.profiles.failWrites = true;

    expect(
      await container.read(profileProvider.notifier).setBillReminders(false),
      isFalse,
    );
    expect(container.read(billRemindersProvider), isTrue);
  });

  test('a failed profile save changes nothing', () async {
    await signIn();
    backend.profiles.failWrites = true;

    expect(
      await container.read(profileProvider.notifier).updateDisplayName('X'),
      isFalse,
    );
    expect(container.read(displayNameProvider), 'Majed');
  });

  test('a token refresh (same user again) does not reload the data', () async {
    await signIn();
    await changeData();
    // Changed behind the app's back: a reload would pick this up.
    backend.budget.of(testUserId).clear();

    // Supabase repeats the signed-in user on token refresh.
    await auth().signIn(email: testEmail, password: testPassword);

    expect(container.read(loadedBudgetLimitsProvider), hasLength(3));
  });

  test('a stored session starts signed in', () {
    final restored = FakeBackend(); // signedIn: true
    final c = restored.container();
    addTearDown(c.dispose);

    expect(c.read(authProvider)?.id, testUserId);
  });
}
