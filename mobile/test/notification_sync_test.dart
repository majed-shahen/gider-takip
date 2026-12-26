import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/l10n/app_language.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/groups/providers/groups_providers.dart';
import 'package:mobile/features/notifications/providers/notification_providers.dart';
import 'package:mobile/features/profile/providers/language_provider.dart';
import 'package:mobile/features/profile/providers/profile_providers.dart';

import 'helpers/fake_backend.dart';

/// "Now" in Turkey for every test here.
final now = DateTime(2026, 12, 12, 9);

const houseId = 'group-kuzeykent';

/// The test user with one personal bill (due Dec 20), one group bill of
/// Kuzeykent Evi (due Dec 22) and a personal rent on the 15th.
FakeBackend backendWithData() {
  final backend = FakeBackend();
  backend.bills.billsOf(testUserId)
    ..clear()
    ..add(
      Bill(
        id: 'elektrik',
        type: BillType.elektrik,
        amountKurus: 30000,
        dueDate: DateTime(2026, 12, 20),
        owner: ExpenseOwner.me,
      ),
    );
  backend.bills.groupBills.add(
    Bill(
      id: 'house-su',
      type: BillType.su,
      amountKurus: 21000,
      dueDate: DateTime(2026, 12, 22),
      owner: ExpenseOwner.shared,
      groupId: houseId,
    ),
  );
  backend.bills.recurringOf(testUserId)
    ..clear()
    ..add(
      const RecurringExpense(
        id: 'kira',
        title: 'Kira',
        amountKurus: 800000,
        dayOfMonth: 15,
        category: ExpenseCategory.kira,
        owner: ExpenseOwner.me,
      ),
    );
  return backend;
}

Future<ProviderContainer> start(FakeBackend backend) async {
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      turkeyNowProvider.overrideWithValue(() => now),
    ],
    retry: FakeBackend.noRetry,
  );
  addTearDown(container.dispose);
  container.read(authProvider);
  container.listen(reminderSyncProvider, (_, _) {});
  await container.read(profileProvider.future);
  await container.read(billsProvider.future);
  await container.read(recurringExpensesProvider.future);
  await container.read(myGroupsProvider.future);
  await settle(container);
  return container;
}

/// Lets the providers re-plan and the fake sync finish.
Future<void> settle(ProviderContainer container) async {
  for (var i = 0; i < 5; i++) {
    container.read(reminderSyncProvider);
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  testWidgets('scheduled after the data loads', (tester) async {
    final backend = backendWithData();
    await tester.runAsync(() => start(backend));

    expect(backend.notifications.scheduledBodies, [
      'Kira yarın — ₺8.000',
      'Elektrik faturası 3 gün sonra — ₺300',
      'Su faturası 3 gün sonra — ₺210 (Kuzeykent Evi)',
      'Elektrik faturası bugün son gün — ₺300',
      'Su faturası bugün son gün — ₺210 (Kuzeykent Evi)',
      'Kira yarın — ₺8.000',
    ]);
  });

  testWidgets('a new language plans the reminders again in it', (tester) async {
    addTearDown(() => appLanguage = AppLanguage.tr);
    final backend = backendWithData();
    await tester.runAsync(() async {
      final container = await start(backend);
      await container.read(appLanguageProvider.notifier).choose(AppLanguage.en);
      await settle(container);
    });

    expect(backend.notifications.scheduledBodies, [
      'Kira tomorrow — ₺8,000',
      'Electricity bill is due in 3 days — ₺300',
      'Water bill is due in 3 days — ₺210 (Kuzeykent Evi)',
      'Electricity bill is due today — ₺300',
      'Water bill is due today — ₺210 (Kuzeykent Evi)',
      'Kira tomorrow — ₺8,000',
    ]);
  });

  testWidgets('paying a bill cancels its two reminders', (tester) async {
    final backend = backendWithData();
    await tester.runAsync(() async {
      final container = await start(backend);
      await container.read(billsProvider.notifier).markPaid('elektrik');
      await settle(container);
    });

    expect(
      backend.notifications.scheduledBodies.where(
        (b) => b.startsWith('Elektrik'),
      ),
      isEmpty,
    );
    expect(backend.notifications.scheduled, hasLength(4));
  });

  testWidgets('a new rent amount is rescheduled with the new text', (
    tester,
  ) async {
    final backend = backendWithData();
    await tester.runAsync(() async {
      final container = await start(backend);
      final rent = container
          .read(recurringExpensesProvider)
          .requireValue
          .single;
      await container
          .read(recurringExpensesProvider.notifier)
          .edit(rent.copyWith(amountKurus: 900000));
      await settle(container);
    });

    final rents = backend.notifications.scheduledBodies.where(
      (b) => b.startsWith('Kira'),
    );
    expect(rents, ['Kira yarın — ₺9.000', 'Kira yarın — ₺9.000']);
  });

  testWidgets('switch off: nothing stays scheduled', (tester) async {
    final backend = backendWithData();
    await tester.runAsync(() async {
      final container = await start(backend);
      expect(backend.notifications.scheduled, isNotEmpty);
      await container.read(profileProvider.notifier).setBillReminders(false);
      await settle(container);
    });

    expect(backend.notifications.scheduled, isEmpty);
  });

  testWidgets('switched off before start: nothing is scheduled', (
    tester,
  ) async {
    final backend = backendWithData();
    backend.profiles.rows[testUserId] = backend.profiles.rows[testUserId]!
        .copyWith(billRemindersEnabled: false);
    await tester.runAsync(() => start(backend));

    expect(backend.notifications.scheduled, isEmpty);
    expect(backend.notifications.syncs, 0);
  });

  testWidgets('signing out cancels every reminder', (tester) async {
    final backend = backendWithData();
    await tester.runAsync(() async {
      final container = await start(backend);
      await container.read(authProvider.notifier).signOut();
      await settle(container);
    });

    expect(backend.notifications.scheduled, isEmpty);
  });

  testWidgets('on resume, a bill another member paid is cancelled', (
    tester,
  ) async {
    final backend = backendWithData();
    await tester.runAsync(() async {
      await start(backend);
      // Ayşe pays the water bill on her phone; my app only learns it from
      // the database.
      final i = backend.bills.groupBills.indexWhere((b) => b.id == 'house-su');
      backend.bills.groupBills[i] = backend.bills.groupBills[i].copyWith(
        paidAt: DateTime(2026, 12, 12),
        paidBy: 'someone-else',
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });

    expect(
      backend.notifications.scheduledBodies.where((b) => b.startsWith('Su')),
      isEmpty,
    );
    expect(backend.notifications.scheduled, hasLength(4));
  });
}
