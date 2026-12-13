import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/providers/today_provider.dart';
import 'package:mobile/core/utils/date_format.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/expenses/providers/history_providers.dart';
import 'package:mobile/features/home/providers/home_providers.dart';
import 'package:mobile/features/report/providers/report_providers.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

/// Ö2: "today" / "this month" move on while the app stays open.
/// The seed data lives in the real current month, so the fake clock is set
/// around the end of that month.
void main() {
  final real = DateTime.now();
  final lastDay = DateTime(real.year, real.month + 1, 0);
  final nextMonth = DateTime(real.year, real.month + 1);

  late FakeBackend backend;
  late ProviderContainer container;
  late DateTime now;

  setUp(() async {
    now = DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59);
    backend = FakeBackend()..clock = () => now;
    container = backend.container();
    await FakeBackend.loaded(container);
  });
  tearDown(() => container.dispose());

  void moveClock(DateTime to) {
    now = to;
    container.read(todayProvider.notifier).refresh();
  }

  int marketSpent() => container
      .read(budgetProgressProvider)
      .firstWhere((b) => b.limit.contains(ExpenseCategory.market))
      .spentKurus;

  test('a resume on the same day changes nothing', () {
    var changes = 0;
    container.listen(todayProvider, (_, _) => changes++);
    container.listen(currentMonthProvider, (_, _) => changes++);
    moveClock(DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 30));
    expect(changes, 0);
    expect(container.read(todayProvider), dateOnly(lastDay));
  });

  test('midnight: "Kira yarın" shows the evening before, then goes', () {
    // The seed rent is due on the 1st: tomorrow.
    expect(
      container.read(recurringRemindersProvider),
      contains(startsWith('Ev kirası yarın')),
    );
    moveClock(nextMonth.add(const Duration(seconds: 1)));
    expect(container.read(recurringRemindersProvider), isEmpty);
  });

  test('month end: Home, Bütçe and Rapor start the new month', () async {
    expect(container.read(monthlySpentProvider), 1368000);
    expect(marketSpent(), greaterThan(0));
    expect(
      container.read(reportMonthProvider),
      DateTime(real.year, real.month),
    );

    moveClock(nextMonth.add(const Duration(seconds: 1)));
    // The new month's rent (due on the 1st) is recorded by itself.
    await container.read(expensesProvider.future);
    await pumpEventQueue();
    await container.read(expensesProvider.future);

    final home = container.read(homeSummaryProvider);
    expect(home.monthLabel, formatTrMonth(nextMonth));
    expect(container.read(monthlySpentProvider), 750000);
    expect(marketSpent(), 0);
    expect(container.read(reportMonthProvider), nextMonth);
    expect(
      container
          .read(loadedExpensesProvider)
          .where(
            (e) => e.recurringId != null && e.date.month == nextMonth.month,
          ),
      hasLength(1),
    );
  });

  test('Geçmiş: yesterday\'s expenses move from "Bugün" to "Dün"', () {
    // The clock on the newest expense's day, just before midnight.
    final newest = container.read(historyGroupsProvider).first.day;
    moveClock(DateTime(newest.year, newest.month, newest.day, 23, 59));
    expect(container.read(historyGroupsProvider).first.label, 'Bugün');
    moveClock(DateTime(newest.year, newest.month, newest.day + 1, 0, 0, 1));
    expect(container.read(historyGroupsProvider).first.label, 'Dün');
  });

  testWidgets('the midnight timer refreshes Home while the app is open', (
    tester,
  ) async {
    var clock = DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 50);
    final fake = FakeBackend()..clock = () => clock;
    await pumpApp(tester, backend: fake);
    expect(find.textContaining('Ev kirası yarın'), findsOneWidget);

    // 11 seconds later it's the 1st: the timer fires a second after midnight.
    clock = nextMonth.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ev kirası yarın'), findsNothing);
  });

  testWidgets('a resume after midnight refreshes too', (tester) async {
    var clock = DateTime(lastDay.year, lastDay.month, lastDay.day, 22);
    final fake = FakeBackend()..clock = () => clock;
    await pumpApp(tester, backend: fake);
    expect(find.textContaining('Ev kirası yarın'), findsOneWidget);

    clock = nextMonth.add(const Duration(hours: 8));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ev kirası yarın'), findsNothing);
  });
}
