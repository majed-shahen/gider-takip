import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/date_format.dart';
import 'package:mobile/features/report/data/ai_report.dart';
import 'package:mobile/features/report/data/month_report.dart';
import 'package:mobile/features/report/presentation/report_screen.dart';
import 'package:mobile/features/report/presentation/widgets/summary_card.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  final thisMonth = monthStart(DateTime.now());
  final lastMonth = addMonths(thisMonth, -1);

  /// A personal expense in the fake database, on the 10th of [month].
  Expense expenseIn(DateTime month, int kurus, ExpenseCategory category) =>
      Expense(
        id: 'report-${month.month}-$kurus',
        title: 'Test',
        amountKurus: kurus,
        category: category,
        date: DateTime(month.year, month.month, 10),
        owner: ExpenseOwner.me,
        source: ExpenseSource.manual,
      );

  /// The seed (₺13.680 this month, Market ₺2.140) plus ₺2.000 of Market
  /// last month.
  FakeBackend backendWithLastMonth() {
    final backend = FakeBackend();
    backend.expenses
        .of(testUserId)
        .add(expenseIn(lastMonth, 200000, ExpenseCategory.market));
    return backend;
  }

  /// No expenses at all: no seed rows, no rent that would be recorded on
  /// load, no group expenses.
  FakeBackend emptyBackend() {
    final backend = FakeBackend();
    backend.expenses.of(testUserId).clear();
    backend.bills.recurringOf(testUserId).clear();
    backend.expenses.groupRows.clear();
    backend.expenses.groupRecurring.clear();
    return backend;
  }

  /// The big "Toplam harcama" amount.
  Finder total(String text) => find.descendant(
    of: find.byType(SummaryCard),
    matching: find.byWidgetPredicate(
      (w) => w is Text && w.data == text && w.style?.fontSize == 30,
    ),
  );

  Future<FakeBackend> openReport(
    WidgetTester tester, {
    FakeBackend? backend,
  }) async {
    final b = await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Rapor'));
    await tester.pumpAndSettle();
    return b;
  }

  Finder inScreen(Finder finder) =>
      find.descendant(of: find.byType(ReportScreen), matching: finder);

  /// Scrolls Rapor until [finder] is built and on screen.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: inScreen(find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
  }

  Finder arrow(String tooltip) => find.widgetWithIcon(
    IconButton,
    tooltip == 'Önceki ay' ? Icons.chevron_left : Icons.chevron_right,
  );

  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<IconButton>(button).onPressed != null;

  testWidgets('shows this month: total, change, category % and change', (
    tester,
  ) async {
    await openReport(tester, backend: backendWithLastMonth());

    expect(find.text(formatTrMonth(thisMonth)), findsOneWidget);
    // No future months.
    expect(enabled(tester, arrow('Sonraki ay')), isFalse);
    expect(total('₺13.680'), findsOneWidget);
    // ₺13.680 against ₺2.000: +584%.
    expect(find.text('Geçen aya göre +%584'), findsOneWidget);

    // Market ₺2.140 of ₺13.680 = %16; ₺2.000 last month → ↑ %7.
    await scrollTo(tester, find.text('%16 · bu ay'));
    expect(find.text('↑ %7'), findsOneWidget);
    // Categories without spending last month are new.
    expect(find.text('Yeni'), findsWidgets);
  });

  testWidgets('‹ › switch months; ‹ stops at the oldest expense', (
    tester,
  ) async {
    await openReport(tester, backend: backendWithLastMonth());

    await tester.tap(arrow('Önceki ay'));
    await tester.pumpAndSettle();

    expect(find.text(formatTrMonth(lastMonth)), findsOneWidget);
    expect(total('₺2.000'), findsOneWidget);
    expect(enabled(tester, arrow('Önceki ay')), isFalse);
    expect(enabled(tester, arrow('Sonraki ay')), isTrue);

    await tester.tap(arrow('Sonraki ay'));
    await tester.pumpAndSettle();
    expect(find.text(formatTrMonth(thisMonth)), findsOneWidget);
  });

  testWidgets('a bar of "Son 6 ay" opens its month', (tester) async {
    await openReport(tester, backend: backendWithLastMonth());

    // The bars are labelled with the first 3 letters: "Kas".
    final bar = find.text(trMonthName(lastMonth).substring(0, 3));
    await scrollTo(tester, bar);
    await tester.tap(bar);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text(formatTrMonth(lastMonth)));
    expect(total('₺2.000'), findsOneWidget);
  });

  testWidgets('a group expense counts only my share', (tester) async {
    final backend = emptyBackend();
    backend.expenses
        .of(testUserId)
        .add(expenseIn(thisMonth, 10000, ExpenseCategory.market));
    // A ₺300 group expense split three ways: my share is ₺100.
    backend.expenses.groupRows.add(
      FakeGroupExpense(
        Expense(
          id: 'report-group',
          title: 'Ortak market',
          amountKurus: 30000,
          category: ExpenseCategory.market,
          date: DateTime(thisMonth.year, thisMonth.month, 11),
          owner: ExpenseOwner.shared,
          source: ExpenseSource.manual,
          groupId: backend.groups.groups.first.id,
        ),
        {testUserId: 10000, 'user-b': 10000, 'user-c': 10000},
        paidBy: testUserId,
      ),
    );
    await openReport(tester, backend: backend);

    // ₺100 personal + my ₺100 share, not ₺400.
    expect(total('₺200'), findsOneWidget);
  });

  testWidgets('an empty month: friendly empty state, AI button disabled', (
    tester,
  ) async {
    await openReport(tester, backend: emptyBackend());

    expect(find.text('Bu ay harcama yok'), findsOneWidget);
    expect(find.byType(SummaryCard), findsNothing);
    final button = find.widgetWithText(FilledButton, 'AI raporu oluştur');
    await scrollTo(tester, button);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(
      find.text('Bu ay harcama olmadığı için rapor oluşturulamaz.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved AI report is shown without calling the model', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.reports.saved['$testUserId|${monthKey(thisMonth)}'] = AiReport(
      month: thisMonth,
      insights: const [
        AiInsight(
          kind: InsightKind.forecast,
          title: 'Tahmin.',
          text: 'Bu hızla ay sonunda ₺14.000 olabilir.',
        ),
      ],
      createdAt: DateTime(2026, 12, 12, 9, 30),
    );
    await openReport(tester, backend: backend);

    await scrollTo(tester, find.textContaining('Bu hızla ay sonunda'));
    expect(find.text('Oluşturuldu: 12 Aralık, 09:30'), findsOneWidget);
    expect(find.text('Yenile'), findsOneWidget);
    expect(find.text('AI raporu oluştur'), findsNothing);
    expect(backend.reports.generateCalls, 0);
  });

  testWidgets('"AI raporu oluştur" shows the new cards', (tester) async {
    final backend = await openReport(tester);

    final button = find.text('AI raporu oluştur');
    await scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(backend.reports.generateCalls, 1);
    await scrollTo(tester, find.textContaining('Market harcaman %12 düştü.'));
    expect(find.textContaining('₺340 fazla'), findsOneWidget);
  });

  testWidgets('3 a day: oluştur + 2 Yenile work, the next shows the limit', (
    tester,
  ) async {
    final backend = await openReport(tester);

    final create = find.text('AI raporu oluştur');
    await scrollTo(tester, create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await scrollTo(tester, find.text('Yenile'));
      await tester.tap(find.text('Yenile'));
      await tester.pumpAndSettle();
    }
    expect(backend.reports.generateCalls, 3);
    expect(find.text(ReportError.dailyLimit.message), findsNothing);

    await tester.tap(find.text('Yenile'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text(ReportError.dailyLimit.message));
    expect(
      find.text('Bugün en fazla 3 rapor oluşturabilirsin. Yarın tekrar dene.'),
      findsOneWidget,
    );
    // The saved report stays on screen.
    expect(find.textContaining('₺340 fazla'), findsOneWidget);
  });
}
