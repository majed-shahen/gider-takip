import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mobile/core/widgets/user_avatar.dart';
import 'package:mobile/features/bank/data/sms_source.dart';
import 'package:mobile/features/auth/data/auth_repository.dart';
import 'package:mobile/features/profile/presentation/profile_screen.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  late FakeBackend backend;

  /// Home → avatar → Profil.
  Future<void> openProfile(WidgetTester tester) async {
    backend = await pumpApp(tester);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the user, income and limit count', (tester) async {
    await openProfile(tester);

    expect(find.text('Majed'), findsOneWidget);
    expect(find.text('majed@example.com'), findsOneWidget);
    expect(find.text('₺22.000'), findsOneWidget);
    expect(find.text('4 limit'), findsOneWidget);
    expect(find.text('Bütçe limitleri'), findsOneWidget);
  });

  testWidgets('changing income updates Home right away', (tester) async {
    await openProfile(tester);

    await tester.tap(find.text('Aylık gelir (maaş)'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '25000', backspaces: 5);
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('₺25.000'), findsOneWidget);

    await goBack(tester);
    // ₺25.000 − ₺13.680 = ₺11.320,00
    expect(find.text('₺11.320,00'), findsOneWidget);
    expect(find.text('₺25.000'), findsOneWidget); // Gelir box
  });

  testWidgets('editing the name updates the greeting', (tester) async {
    await openProfile(tester);

    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ayşe');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Ayşe'), findsOneWidget);

    await goBack(tester);
    expect(find.text('Merhaba, Ayşe'), findsOneWidget);
    expect(find.text('A'), findsOneWidget); // avatar initial
  });

  testWidgets('an empty name is rejected', (tester) async {
    await openProfile(tester);

    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '  ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Ad gerekli'), findsOneWidget);
  });

  testWidgets('rows open Budget and Bills; the bank switch is saved', (
    tester,
  ) async {
    await openProfile(tester);
    // An Android phone where the SMS permission is already given (the
    // permission flow itself is in bank_alert_test.dart).
    backend.sms.permission = SmsPermission.granted;

    final bankSwitch = find.byType(Switch).first;
    expect(tester.widget<Switch>(bankSwitch).value, isFalse); // off by default
    await tester.tap(bankSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(bankSwitch).value, isTrue);
    expect(backend.profiles.rows[testUserId]!.bankReadingEnabled, isTrue);

    await tester.tap(find.text('Bütçe limitleri'));
    await tester.pumpAndSettle();
    expect(find.text('+ Yeni limit ekle'), findsOneWidget);
    await goBack(tester);

    await tester.tap(find.text('Tekrarlanan giderler ve faturalar'));
    await tester.pumpAndSettle();
    expect(find.text('Tekrarlanan giderler'), findsOneWidget);
  });

  testWidgets('sign out goes to Onboarding and keeps routes blocked', (
    tester,
  ) async {
    await openProfile(tester);

    // Change something, so we can see it reset after signing in again.
    await tester.tap(find.text('Aylık gelir (maaş)'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '25000', backspaces: 5);
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    // "İptal" keeps the user signed in.
    // The button is at the bottom of the list, not built until scrolled to.
    await tester.scrollUntilVisible(
      find.text('Çıkış yap'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // Built, but maybe just below the edge (the reset buttons are above it).
    await tester.ensureVisible(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    expect(find.text('Çıkış yapılsın mı?'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Başlayalım'), findsNothing);

    // Confirm.
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Çıkış yap'));
    await tester.pumpAndSettle();
    expect(find.text('Başlayalım'), findsOneWidget);

    // Protected routes stay blocked.
    final router = GoRouter.of(tester.element(find.text('Başlayalım')));
    for (final path in ['/home', '/profile', '/budget']) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.text('Başlayalım'), findsOneWidget, reason: path);
    }

    // Signing in again: the income was saved in the profile, so it stays.
    await tester.tap(find.text('Zaten hesabım var'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'ornek@mail.com'),
      testEmail,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '••••••••'),
      testPassword,
    );
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();
    expect(find.text('₺25.000'), findsOneWidget);
    // ₺25.000 − ₺13.680 (in-memory expenses, reset to the seed)
    expect(find.text('₺11.320,00'), findsOneWidget);
  });

  testWidgets('a failed save shows an error and keeps the sheet open', (
    tester,
  ) async {
    await openProfile(tester);
    backend.profiles.failWrites = true;

    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ayşe');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Kaydedilemedi. Tekrar dene.'), findsOneWidget);
    expect(find.text('Adını düzenle'), findsOneWidget); // sheet still open
    expect(backend.profiles.rows[testUserId]!.displayName, 'Majed');
  });

  testWidgets('saved name and income are written to the profile', (
    tester,
  ) async {
    await openProfile(tester);

    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ayşe');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Aylık gelir (maaş)'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '25000', backspaces: 5);
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    final row = backend.profiles.rows[testUserId]!;
    expect(row.displayName, 'Ayşe');
    expect(row.monthlyIncomeKurus, 2500000);
  });

  testWidgets('sign out without internet keeps the user signed in', (
    tester,
  ) async {
    await openProfile(tester);
    backend.auth.failNext = AuthFailureKind.network;

    await tester.scrollUntilVisible(
      find.text('Çıkış yap'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // Built, but maybe just below the edge (the reset buttons are above it).
    await tester.ensureVisible(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Çıkış yap'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.',
      ),
      findsOneWidget,
    );
    expect(find.byType(ProfileScreen), findsOneWidget);
  });
}
