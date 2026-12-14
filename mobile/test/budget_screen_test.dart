import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/user_avatar.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Home → avatar → Profil → Bütçe limitleri (the designed path).
  Future<FakeBackend> openBudget(
    WidgetTester tester, {
    FakeBackend? backend,
  }) async {
    final b = await pumpApp(tester, backend: backend);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pumpAndSettle();
    return b;
  }

  /// The limits saved in the fake database, as (category, kuruş).
  List<(ExpenseCategory, int)> saved(FakeBackend backend) => [
    for (final l in backend.budget.of(testUserId))
      (l.categories.single, l.limitKurus),
  ];

  /// Adds an expense through the "+" button on Home.
  Future<void> addExpense(
    WidgetTester tester, {
    required String digits,
    required String category,
  }) async {
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    await enterAmount(tester, digits);
    await tester.tap(find.text(category));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the mockup cards and banner', (tester) async {
    await openBudget(tester);

    expect(find.text('₺1.860 kaldı'), findsOneWidget); // Market
    expect(find.text('₺210 kaldı · dikkat'), findsOneWidget); // Yeme-İçme
    expect(find.text('₺120 aşıldı'), findsOneWidget); // Eğlence
    expect(find.text('₺400 kaldı'), findsOneWidget); // Ulaşım
    expect(find.textContaining("limitinin %86'sını kullandın"), findsOneWidget);
  });

  testWidgets('a new expense updates its card', (tester) async {
    await pumpApp(tester);
    await addExpense(tester, digits: '100', category: 'Yeme-İçme');

    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pumpAndSettle();

    expect(find.text('₺110 kaldı · dikkat'), findsOneWidget);
    expect(find.textContaining("%92'sini kullandın"), findsOneWidget);
  });

  testWidgets('add, edit and delete a limit', (tester) async {
    final backend = await openBudget(tester);

    // Add a Kişisel bakım limit of ₺1.000 (₺490 spent in the seed).
    await tester.tap(find.text('+ Yeni limit ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kişisel bakım'));
    await enterAmount(tester, '1000');
    await tester.pump(); // rebuild so Kaydet is enabled
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('₺510 kaldı'), findsOneWidget);
    expect(saved(backend).last, (ExpenseCategory.kisiselBakim, 100000));

    // Edit it down to ₺500 → warning.
    await tester.tap(find.text('₺510 kaldı'));
    await tester.pumpAndSettle();
    expect(find.text('Kişisel bakım limiti'), findsOneWidget);
    await enterAmount(tester, '500', backspaces: 4);
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('₺10 kaldı · dikkat'), findsOneWidget);
    // Same row (still last), new amount.
    expect(saved(backend), hasLength(5));
    expect(saved(backend).last, (ExpenseCategory.kisiselBakim, 50000));

    // Delete it.
    await tester.tap(find.text('₺10 kaldı · dikkat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limiti sil'));
    await tester.pumpAndSettle();
    expect(find.text('₺10 kaldı · dikkat'), findsNothing);
    expect(saved(backend), hasLength(4));
  });

  testWidgets('combined limit: taken categories are disabled, "Aç" opens '
      'their limit (task 39)', (tester) async {
    final backend = await openBudget(tester);
    await tester.tap(find.text('+ Yeni limit ekle'));
    await tester.pumpAndSettle();

    // Market is in its own limit: dimmed; a tap shows why, not selects.
    expect(find.text("Market zaten 'Market' limitinde"), findsNothing);
    await tester.tap(find.text('Market').last); // the chip, not the card
    await tester.pump();
    expect(find.text("Market zaten 'Market' limitinde"), findsOneWidget);

    // Kişisel bakım (₺490) + Sebze-Meyve (₺0) under one ₺1.000 limit.
    await tester.tap(find.text('Kişisel bakım'));
    await tester.tap(find.text('Sebze-Meyve'));
    await enterAmount(tester, '1000');
    await tester.pump();
    expect(find.text('Kişisel bakım + Sebze-Meyve'), findsOneWidget); // hint
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Kişisel bakım + Sebze-Meyve'), findsOneWidget); // card
    expect(find.text('₺510 kaldı'), findsOneWidget);
    expect(backend.budget.of(testUserId).last.categories, [
      ExpenseCategory.kisiselBakim,
      ExpenseCategory.sebzeMeyve,
    ]);

    // A new limit: "Aç" next to Market opens the Market limit instead.
    await tester.ensureVisible(find.text('+ Yeni limit ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Yeni limit ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Market').last); // the chip, not the card
    await tester.pump();
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    expect(find.text('Market limiti'), findsOneWidget);
  });

  testWidgets('a new account sees the empty state', (tester) async {
    final backend = FakeBackend();
    backend.budget.of(testUserId).clear();
    await openBudget(tester, backend: backend);

    expect(find.text('Henüz limit yok'), findsOneWidget);
    expect(find.text('+ Yeni limit ekle'), findsOneWidget);
    expect(find.textContaining('kullandın'), findsNothing); // no banner
  });

  testWidgets('Profil shows "Henüz yok" without limits', (tester) async {
    final backend = FakeBackend();
    backend.budget.of(testUserId).clear();
    await pumpApp(tester, backend: backend);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();

    expect(find.text('Henüz yok'), findsOneWidget);
  });

  testWidgets('a loader is shown while the limits load', (tester) async {
    final backend = FakeBackend();
    final gate = Completer<void>();
    // Held from the start: Home's bell (task 45) loads the limits too.
    backend.budget.gate = gate;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    backend.budget.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('₺400 kaldı'), findsOneWidget);
  });

  testWidgets('a failed load shows "Tekrar dene", which loads them', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.budget.failNext = const SocketException('offline');
    await openBudget(tester, backend: backend);

    expect(find.text(networkErrorMessage), findsOneWidget);
    expect(find.text('+ Yeni limit ekle'), findsNothing);

    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text(networkErrorMessage), findsNothing);
    expect(find.text('₺400 kaldı'), findsOneWidget);
  });

  testWidgets('a failed save shows the error and keeps the sheet open', (
    tester,
  ) async {
    final backend = await openBudget(tester);
    await tester.tap(find.text('₺400 kaldı')); // Ulaşım
    await tester.pumpAndSettle();
    await enterAmount(tester, '900', backspaces: 3);
    await tester.pump();

    backend.budget.failNext = const SocketException('offline');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text(networkErrorMessage), findsOneWidget);
    expect(find.text('Ulaşım limiti'), findsOneWidget); // still open
    expect(saved(backend).last, (ExpenseCategory.ulasim, 80000));

    // Trying again works.
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Ulaşım limiti'), findsNothing);
    expect(saved(backend).last, (ExpenseCategory.ulasim, 90000));
  });

  group('SnackBar on Home after saving an expense', () {
    testWidgets('shows when the category moves into warning', (tester) async {
      await pumpApp(tester);
      // Ulaşım: ₺400 of ₺800 → +₺250 = ₺650 (81 %).
      await addExpense(tester, digits: '250', category: 'Ulaşım');

      expect(find.text('Son harcamalar'), findsOneWidget); // back on Home
      expect(find.text("Ulaşım limitinin %81'i kullanıldı"), findsOneWidget);
    });

    testWidgets('shows when the category goes over the limit', (tester) async {
      await pumpApp(tester);
      // Yeme-İçme: ₺1.290 of ₺1.500 → +₺250 = ₺1.540.
      await addExpense(tester, digits: '250', category: 'Yeme-İçme');

      expect(find.text('Yeme-İçme limiti ₺40 aşıldı'), findsOneWidget);
    });

    testWidgets('no SnackBar when it was already over the limit', (
      tester,
    ) async {
      // Budget was never opened, so the limits load during the save.
      await pumpApp(tester);
      // Eğlence: ₺720 of ₺600 → already exceeded before this expense.
      await addExpense(tester, digits: '50', category: 'Eğlence');

      expect(find.text('Son harcamalar'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('no SnackBar while still under 80 %', (tester) async {
      await pumpApp(tester);
      // Market: ₺2.140 of ₺4.000 → +₺100 = ₺2.240 (56 %).
      await addExpense(tester, digits: '100', category: 'Market');

      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
