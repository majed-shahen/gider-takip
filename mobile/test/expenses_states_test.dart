import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/widgets/owner_toggle.dart';
import 'package:mobile/core/widgets/segmented_toggle.dart';
import 'package:mobile/core/models/expense.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

/// A signed-in user with nothing saved yet (a brand-new account).
FakeBackend _emptyAccount() {
  final backend = FakeBackend();
  backend.expenses.of(testUserId).clear();
  backend.bills.billsOf(testUserId).clear();
  backend.bills.recurringOf(testUserId).clear();
  return backend;
}

void main() {
  group('empty states', () {
    testWidgets('Home: "Henüz harcama yok" and a ₺0 month', (tester) async {
      await pumpApp(tester, backend: _emptyAccount());

      expect(find.text('Son harcamalar'), findsOneWidget);
      expect(find.text('Henüz gider yok'), findsOneWidget);
      expect(find.text('+ butonuyla ilk giderini ekle.'), findsOneWidget);
    });

    testWidgets('History: "Henüz harcama yok"', (tester) async {
      await pumpApp(tester, backend: _emptyAccount());
      await tester.tap(find.text('Geçmiş'));
      await tester.pumpAndSettle();

      expect(find.text('Henüz gider yok'), findsOneWidget);
    });

    testWidgets('Bills: no bills and no recurring expenses', (tester) async {
      await pumpApp(tester, backend: _emptyAccount());
      await tester.tap(find.text('Faturalar'));
      await tester.pumpAndSettle();

      expect(find.text('Henüz fatura yok'), findsOneWidget);
      expect(find.text('Tekrarlanan gider yok'), findsOneWidget);
    });
  });

  testWidgets('a loader is shown while the expenses load', (tester) async {
    final backend = FakeBackend();
    final gate = Completer<void>();
    backend.expenses.gate = gate;

    await pumpApp(tester, backend: backend, settle: false);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('ŞOK Market'), findsNothing);

    backend.expenses.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('ŞOK Market'), findsOneWidget);
  });

  testWidgets('no internet: Turkish message, "Tekrar dene" loads the data', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.expenses.failNext = const SocketException('Failed host lookup');

    await pumpApp(tester, backend: backend);
    expect(find.text(networkErrorMessage), findsOneWidget);
    expect(find.text('ŞOK Market'), findsNothing);

    // Scroll to it first: on a month's last day Home also shows the
    // "Kira yarın" card, which can push the button below the test screen.
    await tester.ensureVisible(find.text('Tekrar dene'));
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text(networkErrorMessage), findsNothing);
    expect(find.text('ŞOK Market'), findsOneWidget);
  });

  testWidgets('History shows the same error with "Tekrar dene"', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.expenses.failNext = StateError('server error');

    await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Geçmiş'));
    await tester.pumpAndSettle();

    expect(find.text(loadErrorMessage), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  group('Gider ekle', () {
    Future<FakeBackend> openAddExpense(WidgetTester tester) async {
      final backend = await pumpApp(tester);
      await tester.tap(find.byTooltip('Gider ekle'));
      await tester.pumpAndSettle();
      return backend;
    }

    testWidgets('a failed save shows the message and keeps the form', (
      tester,
    ) async {
      final backend = await openAddExpense(tester);
      await enterAmount(tester, '250');
      await tester.tap(find.text('Market'));
      await tester.pump();

      backend.expenses.failNext = const SocketException('offline');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text(networkErrorMessage), findsOneWidget);
      expect(find.text('Gider ekle'), findsOneWidget); // still open
      expect(
        backend.expenses.of(testUserId).any((e) => e.amountKurus == 25000),
        isFalse,
      );

      // Trying again works.
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Son harcamalar'), findsOneWidget);
      expect(
        backend.expenses.of(testUserId).any((e) => e.amountKurus == 25000),
        isTrue,
      );
    });

    testWidgets('"Ortak ev" is disabled without a group', (tester) async {
      final backend = FakeBackend();
      backend.groups.groups.clear();
      await pumpApp(tester, backend: backend);
      await tester.tap(find.byTooltip('Gider ekle'));
      await tester.pumpAndSettle();

      expect(find.text(OwnerToggle.noGroupHint), findsOneWidget);
      await tester.tap(find.text('Ortak Ev'));
      await tester.pump();

      final toggle = tester.widget<SegmentedToggle<ExpenseOwner>>(
        find.byType(SegmentedToggle<ExpenseOwner>),
      );
      expect(toggle.selected, ExpenseOwner.me);
      expect(toggle.disabled, contains(ExpenseOwner.shared));
    });
  });

  testWidgets('marking a bill paid without internet shows the error', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.text('Faturalar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Su'));
    await tester.pumpAndSettle();

    backend.bills.failNext = const SocketException('offline');
    await tester.tap(find.text('Ödendi olarak işaretle'));
    await tester.pumpAndSettle();

    expect(find.text(networkErrorMessage), findsOneWidget);
    expect(find.text('Ödendi olarak işaretle'), findsOneWidget); // sheet open
    expect(
      backend.expenses.of(testUserId).any((e) => e.billId == 'bill-su'),
      isFalse,
    );
  });
}
