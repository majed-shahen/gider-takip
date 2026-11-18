import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mobile/features/auth/data/auth_repository.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  Future<void> openLogin(WidgetTester tester) async {
    await pumpApp(tester, signedIn: false);
    await tester.tap(find.text('Zaten hesabım var'));
    await tester.pumpAndSettle();
  }

  Finder field(String hint) => find.widgetWithText(TextFormField, hint);
  Finder emailField() => field('ornek@mail.com');
  Finder passwordField() => field('••••••••');

  testWidgets('invalid input shows Turkish errors under the fields', (
    tester,
  ) async {
    await openLogin(tester);

    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();
    expect(find.text('E-posta gerekli'), findsOneWidget);
    expect(find.text('Şifre gerekli'), findsOneWidget);

    await tester.enterText(emailField(), 'majed');
    await tester.enterText(passwordField(), '123');
    await tester.pumpAndSettle();
    expect(find.text('Geçerli bir e-posta adresi girin'), findsOneWidget);
    expect(find.text('Şifre en az 6 karakter olmalı'), findsOneWidget);

    // Still on Login.
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
  });

  testWidgets('the eye icon shows and hides the password', (tester) async {
    await openLogin(tester);

    bool obscured() => tester
        .widget<TextField>(
          find.descendant(
            of: passwordField(),
            matching: find.byType(TextField),
          ),
        )
        .obscureText;

    expect(obscured(), isTrue);
    await tester.tap(find.byTooltip('Şifreyi göster'));
    await tester.pump();
    expect(obscured(), isFalse);
    await tester.tap(find.byTooltip('Şifreyi gizle'));
    await tester.pump();
    expect(obscured(), isTrue);
  });

  testWidgets('valid input opens Home and Back cannot return to Login', (
    tester,
  ) async {
    await openLogin(tester);

    await tester.enterText(emailField(), testEmail);
    await tester.enterText(passwordField(), testPassword);
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();

    // The name comes from the profile, not from the email.
    expect(find.text('Merhaba, Majed'), findsOneWidget);
    final router = GoRouter.of(tester.element(find.text('Son harcamalar')));
    expect(router.canPop(), isFalse);
  });

  testWidgets('Google and "Şifremi unuttum" show "Yakında"', (tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Google ile devam et'));
    await tester.pump();
    expect(find.text('Yakında'), findsOneWidget);

    await tester.tap(find.text('Şifremi unuttum'));
    await tester.pump();
    expect(find.text('Yakında'), findsOneWidget);
  });

  testWidgets('"Kayıt ol" opens Register, and signing up opens Home', (
    tester,
  ) async {
    await openLogin(tester);

    await tester.tap(find.text('Kayıt ol'));
    await tester.pumpAndSettle();
    expect(find.text('Hesap oluştur'), findsOneWidget);

    await tester.enterText(field('Adın'), 'Elif');
    await tester.enterText(field('ornek@mail.com'), 'elif@mail.com');
    await tester.enterText(field('En az 6 karakter'), 'secret1');
    await tester.enterText(field('••••••••'), 'secret2');
    await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.pumpAndSettle();
    expect(find.text('Şifreler eşleşmiyor'), findsOneWidget);

    await tester.enterText(field('••••••••'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba, Elif'), findsOneWidget);
  });

  group('auth errors show Turkish messages', () {
    Future<void> signInWith(
      WidgetTester tester,
      String email,
      String password,
    ) async {
      await tester.enterText(emailField(), email);
      await tester.enterText(passwordField(), password);
      await tester.tap(find.text('Giriş yap'));
      await tester.pumpAndSettle();
    }

    Future<void> register(
      WidgetTester tester, {
      required String email,
      String password = 'secret1',
    }) async {
      await tester.tap(find.text('Kayıt ol'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Adın'), 'Elif');
      await tester.enterText(field('ornek@mail.com'), email);
      await tester.enterText(field('En az 6 karakter'), password);
      await tester.enterText(field('••••••••'), password);
      await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
      await tester.pumpAndSettle();
    }

    testWidgets('wrong password: message, still on Login, can retry', (
      tester,
    ) async {
      await openLogin(tester);

      await signInWith(tester, testEmail, 'wrong-password');
      expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
      expect(find.text('Tekrar hoş geldin'), findsOneWidget);

      // The button works again after the error.
      await signInWith(tester, testEmail, testPassword);
      expect(find.text('Merhaba, Majed'), findsOneWidget);
    });

    testWidgets('no internet', (tester) async {
      final backend = await pumpApp(tester, signedIn: false);
      await tester.tap(find.text('Zaten hesabım var'));
      await tester.pumpAndSettle();
      backend.auth.failNext = AuthFailureKind.network;

      await signInWith(tester, testEmail, testPassword);

      expect(
        find.text(
          'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tekrar hoş geldin'), findsOneWidget);
    });

    testWidgets('email already used', (tester) async {
      await openLogin(tester);

      await register(tester, email: testEmail);

      expect(
        find.text('Bu e-posta zaten kayıtlı. Giriş yapmayı dene.'),
        findsOneWidget,
      );
      expect(find.text('Hesap oluştur'), findsOneWidget);
    });

    testWidgets('weak password', (tester) async {
      final backend = await pumpApp(tester, signedIn: false);
      await tester.tap(find.text('Zaten hesabım var'));
      await tester.pumpAndSettle();
      backend.auth.failNext = AuthFailureKind.weakPassword;

      await register(tester, email: 'elif@mail.com');

      expect(
        find.text(
          'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seç.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Confirm email" on: message and back to Login', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(signedIn: false, confirmEmail: true),
      );
      await tester.tap(find.text('Zaten hesabım var'));
      await tester.pumpAndSettle();

      await register(tester, email: 'elif@mail.com');

      expect(
        find.text(
          'Hesabın oluşturuldu. E-postana gelen bağlantıya tıkla, sonra giriş yap.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tekrar hoş geldin'), findsOneWidget);
      expect(find.text('Son harcamalar'), findsNothing);
    });
  });

  testWidgets('a stored session opens Home without signing in', (tester) async {
    await pumpApp(tester); // FakeBackend(signedIn: true) = restored session
    expect(find.text('Merhaba, Majed'), findsOneWidget);
  });

  testWidgets('signed out, a link to /history goes to Onboarding', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false);
    final router = GoRouter.of(tester.element(find.text('Başlayalım')));

    router.go('/history');
    await tester.pumpAndSettle();

    expect(find.text('Başlayalım'), findsOneWidget);
    expect(find.text('Mağaza veya ürün ara'), findsNothing);
  });
}
