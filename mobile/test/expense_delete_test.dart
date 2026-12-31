import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/router/app_routes.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/expenses/data/expense_actions.dart';
import 'package:mobile/features/expenses/presentation/widgets/expense_detail_sheet.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/report/providers/report_providers.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/presentation/receipt_detail_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

const _kuzeykent = 'group-kuzeykent';

Expense _expense({
  String id = 'e',
  ExpenseSource source = ExpenseSource.manual,
  String? groupId,
  String? createdBy,
  String? paidBy,
  String? billId,
  String? recurringId,
  String? receiptId,
}) => Expense(
  id: id,
  title: 'Test',
  amountKurus: 1000,
  category: ExpenseCategory.market,
  date: DateTime(2026, 12, 1),
  owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
  source: source,
  groupId: groupId,
  createdBy: createdBy,
  paidBy: paidBy,
  billId: billId,
  recurringId: recurringId,
  receiptId: receiptId,
);

/// Süt is Ben; Deterjan and Ekmek are Ortak; ₺5 discount (like 0011's
/// receipt). Ben 3743, Ortak 13597.
ScannedReceipt _receipt({bool withShared = true}) => ScannedReceipt(
  status: ScanStatus.ok,
  merchant: 'Migros Test',
  purchasedAt: DateTime.now(),
  totalKurus: withShared ? 17340 : 3850,
  discountKurus: withShared ? 500 : 0,
  items: [
    const ScannedItem(
      name: 'Süt',
      totalKurus: 3850,
      category: ExpenseCategory.market,
    ),
    if (withShared) ...const [
      ScannedItem(
        name: 'Deterjan',
        totalKurus: 12990,
        category: ExpenseCategory.temizlik,
        shared: true,
      ),
      ScannedItem(
        name: 'Ekmek',
        totalKurus: 1000,
        category: ExpenseCategory.market,
        shared: true,
      ),
    ],
  ],
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<void> _tapRow(WidgetTester tester, String title) async {
  // Scroll to it first: on a month's last day Home also shows the
  // "Kira yarın" card, which can push the row below the test screen.
  await tester.ensureVisible(find.text(title).first);
  await tester.tap(find.text(title).first);
  await tester.pumpAndSettle();
}

/// Sil in the sheet, then Sil in the confirm dialog.
Future<void> _deleteFromSheet(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(TextButton, 'Sil'));
  await tester.pumpAndSettle();
}

void main() {
  group('expenseActions (same rules as delete_expense)', () {
    test('personal manual / bank: Düzenle and Sil', () {
      expect(expenseActions(_expense(), 'me'), ExpenseActions.editAndDelete);
      expect(
        expenseActions(_expense(source: ExpenseSource.bank), 'me'),
        ExpenseActions.editAndDelete,
      );
    });

    test('personal receipt: Sil only', () {
      expect(
        expenseActions(
          _expense(source: ExpenseSource.receipt, receiptId: 'r'),
          'me',
        ),
        ExpenseActions.delete,
      );
    });

    test('group: only the payer deletes', () {
      expect(
        expenseActions(_expense(groupId: 'g', createdBy: 'me'), 'me'),
        ExpenseActions.delete,
      );
      expect(
        expenseActions(_expense(groupId: 'g', createdBy: 'other'), 'me'),
        ExpenseActions.none,
      );
      expect(expenseActions(_expense(groupId: 'g'), 'me'), ExpenseActions.none);
    });

    test('group: the payer or the creator deletes (task 44)', () {
      // I scanned it, another member paid.
      expect(
        expenseActions(
          _expense(groupId: 'g', createdBy: 'me', paidBy: 'other'),
          'me',
        ),
        ExpenseActions.delete,
      );
      // Another member scanned it, I paid.
      expect(
        expenseActions(
          _expense(groupId: 'g', createdBy: 'other', paidBy: 'me'),
          'me',
        ),
        ExpenseActions.delete,
      );
      expect(
        expenseActions(
          _expense(groupId: 'g', createdBy: 'other', paidBy: 'other'),
          'me',
        ),
        ExpenseActions.none,
      );
    });

    test('bill and recurring: an info text instead', () {
      expect(
        expenseActions(_expense(billId: 'b'), 'me'),
        ExpenseActions.billInfo,
      );
      expect(
        expenseActions(_expense(recurringId: 'r'), 'me'),
        ExpenseActions.recurringInfo,
      );
      expect(
        expenseActions(
          _expense(groupId: 'g', createdBy: 'me', billId: 'b'),
          'me',
        ),
        ExpenseActions.billInfo,
      );
    });

    test('undo only for a plain personal expense', () {
      expect(canUndoDelete(_expense()), isTrue);
      expect(canUndoDelete(_expense(source: ExpenseSource.bank)), isTrue);
      expect(canUndoDelete(_expense(groupId: 'g')), isFalse);
      expect(
        canUndoDelete(_expense(source: ExpenseSource.receipt, receiptId: 'r')),
        isFalse,
      );
    });
  });

  testWidgets('edit a bank expense: Home, Bütçe and Rapor follow', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    final container = _container(tester);
    await tester.runAsync(() => container.read(budgetLimitsProvider.future));
    final yemeBefore = container
        .read(budgetProgressProvider)
        .firstWhere((b) => b.limit.contains(ExpenseCategory.yemeIcme))
        .spentKurus;
    final reportBefore = container.read(monthReportProvider).totalKurus;

    await _tapRow(tester, 'Kafe Kampüs');
    expect(find.byType(ExpenseDetailSheet), findsOneWidget);
    expect(find.text("Banka SMS'i"), findsOneWidget);
    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();

    expect(find.text('Gideri düzenle'), findsOneWidget);
    expect(find.text('Kime ait?'), findsNothing);
    // ₺95 → ₺120, title → Kahve.
    await enterAmount(tester, '120', backspaces: 2);
    await tester.enterText(
      find.widgetWithText(TextField, 'Kafe Kampüs'),
      'Kahve',
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Gider güncellendi'), findsOneWidget);
    expect(find.text('Kahve'), findsOneWidget);
    // ₺13.680 + ₺25.
    expect(find.text('₺13.705'), findsOneWidget);
    final saved = backend.expenses
        .of(testUserId)
        .singleWhere((e) => e.title == 'Kahve');
    expect(saved.amountKurus, 12000);
    expect(saved.source, ExpenseSource.bank);
    expect(
      container
          .read(budgetProgressProvider)
          .firstWhere((b) => b.limit.contains(ExpenseCategory.yemeIcme))
          .spentKurus,
      yemeBefore + 2500,
    );
    expect(container.read(monthReportProvider).totalKurus, reportBefore + 2500);
  });

  testWidgets('delete a personal expense, then "Geri al" brings it back', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await _tapRow(tester, 'Kafe Kampüs');
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Gider silinsin mi?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();

    expect(find.text('Silindi'), findsOneWidget);
    expect(find.text('Kafe Kampüs'), findsNothing);
    expect(find.text('₺13.585'), findsOneWidget); // ₺13.680 − ₺95
    expect(
      backend.expenses.of(testUserId).where((e) => e.title == 'Kafe Kampüs'),
      isEmpty,
    );

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(find.text('Kafe Kampüs'), findsOneWidget);
    expect(find.text('₺13.680'), findsOneWidget);
    expect(
      backend.expenses.of(testUserId).where((e) => e.title == 'Kafe Kampüs'),
      hasLength(1),
    );
  });

  testWidgets('a group expense I paid: "Grup bakiyeleri değişecek", no undo', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    final group = backend.groups.groups.firstWhere((g) => g.id == _kuzeykent);
    final netBefore = group.nets[testUserId];
    await _container(tester)
        .read(expensesProvider.notifier)
        .addGroupExpense(
          _kuzeykent,
          Expense(
            id: '',
            title: 'Ortak deterjan',
            amountKurus: 30000,
            category: ExpenseCategory.temizlik,
            date: DateTime.now(),
            owner: ExpenseOwner.shared,
            source: ExpenseSource.manual,
          ),
        );
    await tester.pumpAndSettle();
    expect(group.nets[testUserId], netBefore! + 20000);

    await _tapRow(tester, 'Ortak deterjan');
    expect(find.text('Payın ₺100,00'), findsOneWidget);
    expect(find.text('Kuzeykent Evi'), findsOneWidget);
    expect(find.text('Düzenle'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Grup bakiyeleri değişecek.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();

    expect(find.text('Silindi'), findsOneWidget);
    expect(find.text('Geri al'), findsNothing);
    expect(find.text('Ortak deterjan'), findsNothing);
    expect(group.nets[testUserId], netBefore);
    expect(
      backend.expenses.groupRows.where(
        (g) => g.expense.title == 'Ortak deterjan',
      ),
      isEmpty,
    );
  });

  testWidgets('a group expense someone else paid: no Sil (and the server '
      'refuses)', (tester) async {
    final backend = FakeBackend();
    backend.expenses.groupRows.add(
      FakeGroupExpense(
        Expense(
          id: 'g-ahmet',
          title: 'Ahmet market',
          amountKurus: 30000,
          category: ExpenseCategory.market,
          date: DateTime.now(),
          owner: ExpenseOwner.shared,
          source: ExpenseSource.manual,
          groupId: _kuzeykent,
        ),
        {testUserId: 10000, 'user-ahmet': 10000, 'user-yusuf': 10000},
        paidBy: 'user-ahmet',
      ),
    );
    await pumpApp(tester, backend: backend);

    await _tapRow(tester, 'Ahmet market');
    expect(find.byType(ExpenseDetailSheet), findsOneWidget);
    expect(find.text('Sil'), findsNothing);
    expect(find.text('Düzenle'), findsNothing);

    final container = _container(tester);
    final expense = container
        .read(loadedExpensesProvider)
        .singleWhere((e) => e.id == 'g-ahmet');
    await expectLater(
      container.read(expensesProvider.notifier).delete(expense),
      throwsA(
        isA<PostgrestException>().having(
          (e) => e.message,
          'message',
          'not_expense_payer',
        ),
      ),
    );
    expect(backend.expenses.groupRows, hasLength(1));
  });

  testWidgets('a bill expense explains "Geri al" in Faturalar', (tester) async {
    await pumpApp(tester);
    await _tapRow(tester, 'Elektrik faturası');
    expect(find.text(billExpenseInfo), findsOneWidget);
    expect(find.text('Sil'), findsNothing);
  });

  testWidgets('a recurring expense explains Her ay otomatik', (tester) async {
    await pumpApp(tester);
    final rent = _container(tester)
        .read(loadedExpensesProvider)
        .firstWhere((e) => e.recurringId != null);
    showExpenseDetailSheet(tester.element(find.byType(Scaffold).first), rent);
    await tester.pumpAndSettle();
    expect(find.text(recurringExpenseInfo), findsOneWidget);
    expect(find.text('Sil'), findsNothing);
  });

  group('receipts', () {
    Future<FakeBackend> withReceipt(
      WidgetTester tester, {
      required String id,
      required bool withShared,
    }) async {
      final backend = FakeBackend();
      await backend.receipts.save(
        receiptId: id,
        receipt: _receipt(withShared: withShared),
        imagePath: '$testUserId/$id.jpg',
        groupId: withShared ? _kuzeykent : null,
      );
      await pumpApp(tester, backend: backend);
      return backend;
    }

    Future<void> openDetail(WidgetTester tester, String id) async {
      _container(tester)
          .read(routerProvider)
          .push(AppRoutes.receiptDetailPath(id, expenseId: 'expense-$id'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptDetailScreen), findsOneWidget);
    }

    Future<void> deleteFromDetail(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Sil'));
      await tester.pumpAndSettle();
    }

    testWidgets('a row opens the receipt detail with Sil', (tester) async {
      await withReceipt(tester, id: 'r-mine', withShared: false);
      await _tapRow(tester, 'Migros Test');
      expect(find.byType(ReceiptDetailScreen), findsOneWidget);
      expect(find.byTooltip('Sil'), findsOneWidget);
    });

    testWidgets('with an Ortak side: only my side goes, the group keeps its '
        'part', (tester) async {
      final backend = await withReceipt(tester, id: 'r-both', withShared: true);
      final group = backend.groups.groups.firstWhere((g) => g.id == _kuzeykent);
      final netBefore = group.nets[testUserId];
      await openDetail(tester, 'r-both');

      await deleteFromDetail(tester);
      expect(
        find.text('Sadece senin kısmın silinir; ortak kısım grupta kalır.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Sil'));
      await tester.pumpAndSettle();

      expect(find.byType(ReceiptDetailScreen), findsNothing);
      expect(find.text('Silindi'), findsOneWidget);
      // My Ben expense is gone; the group expense and its balance stay.
      expect(
        backend.expenses.of(testUserId).where((e) => e.receiptId == 'r-both'),
        isEmpty,
      );
      expect(
        backend.expenses.groupRows.where(
          (g) => g.expense.receiptId == 'r-both',
        ),
        hasLength(1),
      );
      expect(group.nets[testUserId], netBefore);
      // The receipt keeps only the Ortak items, total = the group amount.
      final kept = backend.receipts.saved['r-both']!.receipt;
      expect(kept.items.every((i) => i.shared), isTrue);
      expect(kept.totalKurus, 13597);
      expect(kept.discountKurus, 393);
      expect(backend.receipts.deleted, isEmpty);
    });

    testWidgets('personal only: the receipt, its items and photo go', (
      tester,
    ) async {
      final backend = await withReceipt(
        tester,
        id: 'r-mine',
        withShared: false,
      );
      await openDetail(tester, 'r-mine');

      await deleteFromDetail(tester);
      expect(find.text('Fiş silinsin mi?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Sil'));
      await tester.pumpAndSettle();

      expect(find.text('Silindi'), findsOneWidget);
      expect(backend.receipts.saved.containsKey('r-mine'), isFalse);
      expect(backend.receipts.deleted, ['$testUserId/r-mine.jpg']);
      expect(find.text('Migros Test'), findsNothing);
    });

    testWidgets('the payer deletes the Ortak side: my Ben side stays', (
      tester,
    ) async {
      final backend = await withReceipt(tester, id: 'r-both', withShared: true);
      final container = _container(tester);
      final groupSide = container
          .read(loadedExpensesProvider)
          .singleWhere((e) => e.receiptId == 'r-both' && e.groupId != null);
      expect(expenseActions(groupSide, testUserId), ExpenseActions.delete);

      await container.read(expensesProvider.notifier).delete(groupSide);
      await tester.pumpAndSettle();

      final kept = backend.receipts.saved['r-both']!.receipt;
      expect(kept.items.map((i) => i.name), ['Süt']);
      expect(kept.totalKurus, 3743);
      expect(
        container
            .read(loadedExpensesProvider)
            .where((e) => e.receiptId == 'r-both'),
        hasLength(1),
      );
      expect(backend.receipts.deleted, isEmpty);
    });
  });

  testWidgets('the sheet offers Sil only to the payer of a group expense', (
    tester,
  ) async {
    // Covered by the server rule; the sheet only offers Sil to the payer.
    await pumpApp(tester);
    final expense = _expense(groupId: _kuzeykent, createdBy: 'user-ahmet');
    showExpenseDetailSheet(
      tester.element(find.byType(Scaffold).first),
      expense,
    );
    await tester.pumpAndSettle();
    expect(find.text('Sil'), findsNothing);
  });

  testWidgets('a failed delete shows the error and keeps the row', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    backend.expenses.failNext = const PostgrestException(
      message: 'bill_expense_use_undo',
    );
    await _tapRow(tester, 'Kafe Kampüs');
    await _deleteFromSheet(tester);
    expect(find.text(billExpenseInfo), findsWidgets);
    expect(
      backend.expenses.of(testUserId).where((e) => e.title == 'Kafe Kampüs'),
      hasLength(1),
    );
  });
}
