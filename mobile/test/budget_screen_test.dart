import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/user_avatar.dart';

import 'helpers/pump_app.dart';

void main() {
  /// Home → avatar → Profil → Bütçe limitleri (the designed path).
  Future<void> openBudget(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pumpAndSettle();
  }

  /// Adds an expense through the "+" button on Home.
  Future<void> addExpense(
    WidgetTester tester, {
    required String digits,
    required String category,
  }) async {
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, digits);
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
    await addExpense(tester, digits: '10000', category: 'Yeme-İçme');

    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pumpAndSettle();

    expect(find.text('₺110 kaldı · dikkat'), findsOneWidget);
    expect(find.textContaining("%92'sini kullandın"), findsOneWidget);
  });

  testWidgets('add, edit and delete a limit', (tester) async {
    await openBudget(tester);

    // Add a Kişisel bakım limit of ₺1.000 (₺490 spent in the seed).
    await tester.tap(find.text('+ Yeni limit ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kişisel bakım'));
    await tester.enterText(find.byType(TextField).first, '100000');
    await tester.pump(); // rebuild so Kaydet is enabled
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('₺510 kaldı'), findsOneWidget);

    // Edit it down to ₺500 → warning.
    await tester.tap(find.text('₺510 kaldı'));
    await tester.pumpAndSettle();
    expect(find.text('Kişisel bakım limiti'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '50000');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('₺10 kaldı · dikkat'), findsOneWidget);

    // Delete it.
    await tester.tap(find.text('₺10 kaldı · dikkat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limiti sil'));
    await tester.pumpAndSettle();
    expect(find.text('₺10 kaldı · dikkat'), findsNothing);
  });

  group('SnackBar on Home after saving an expense', () {
    testWidgets('shows when the category moves into warning', (tester) async {
      await pumpApp(tester);
      // Ulaşım: ₺400 of ₺800 → +₺250 = ₺650 (81 %).
      await addExpense(tester, digits: '25000', category: 'Ulaşım');

      expect(find.text('Son harcamalar'), findsOneWidget); // back on Home
      expect(find.text("Ulaşım limitinin %81'i kullanıldı"), findsOneWidget);
    });

    testWidgets('shows when the category goes over the limit', (tester) async {
      await pumpApp(tester);
      // Yeme-İçme: ₺1.290 of ₺1.500 → +₺250 = ₺1.540.
      await addExpense(tester, digits: '25000', category: 'Yeme-İçme');

      expect(find.text('Yeme-İçme limiti ₺40 aşıldı'), findsOneWidget);
    });

    testWidgets('no SnackBar while still under 80 %', (tester) async {
      await pumpApp(tester);
      // Market: ₺2.140 of ₺4.000 → +₺100 = ₺2.240 (56 %).
      await addExpense(tester, digits: '10000', category: 'Market');

      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
