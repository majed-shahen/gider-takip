import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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

    await tester.enterText(emailField(), 'ayse.yilmaz@mail.com');
    await tester.enterText(passwordField(), 'secret1');
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();

    expect(find.text('Merhaba, Ayse'), findsOneWidget);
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
