import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/auth/data/auth_repository.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

// Task 48: Şifremi unuttum → e-posta → 6-digit code → yeni şifre.
void main() {
  Finder field(String hint) => find.widgetWithText(TextFormField, hint);

  Future<FakeBackend> openReset(WidgetTester tester) async {
    final backend = await pumpApp(tester, signedIn: false);
    await tester.tap(find.text('Zaten hesabım var'));
    await tester.pumpAndSettle();
    // What was typed on Giriş is carried over.
    await tester.enterText(field('ornek@mail.com'), testEmail);
    await tester.tap(find.text('Şifremi unuttum'));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(FilledButton, label));
    await tester.pumpAndSettle();
  }

  Future<void> toPasswordStep(WidgetTester tester) async {
    await tapButton(tester, 'Kod gönder');
    await tester.enterText(field('6 haneli kod'), fakeOtpCode);
    await tapButton(tester, 'Devam et');
  }

  Future<void> setPassword(WidgetTester tester, String password) async {
    await tester.enterText(field('En az 6 karakter'), password);
    await tester.enterText(field('••••••••'), password);
    await tapButton(tester, 'Şifreyi güncelle');
  }

  testWidgets('email → code → new password → Home; the password changed', (
    tester,
  ) async {
    final backend = await openReset(tester);
    expect(find.text('Şifreni sıfırla'), findsOneWidget);

    await tapButton(tester, 'Kod gönder');
    expect(backend.auth.resetCodesSent, 1);
    expect(find.text('Kodu gir'), findsOneWidget);

    await tester.enterText(field('6 haneli kod'), '000000');
    await tapButton(tester, 'Devam et');
    expect(
      find.text(
        'Kod hatalı ya da süresi dolmuş. Kontrol et veya yeni kod iste.',
      ),
      findsOneWidget,
    );

    await tester.enterText(field('6 haneli kod'), fakeOtpCode);
    await tapButton(tester, 'Devam et');
    // The code signed Supabase in, but the app waits for the new password.
    expect(find.text('Yeni şifre'), findsWidgets);
    expect(find.text('Son harcamalar'), findsNothing);

    await setPassword(tester, 'yeni-sifre');
    expect(find.text('Merhaba, Majed'), findsOneWidget);

    await backend.auth.signOut();
    await expectLater(
      backend.auth.signIn(email: testEmail, password: testPassword),
      throwsA(isA<AuthFailure>()),
    );
    await backend.auth.signIn(email: testEmail, password: 'yeni-sifre');
  });

  testWidgets('the old password as the new one shows a message', (
    tester,
  ) async {
    await openReset(tester);
    await toPasswordStep(tester);

    await setPassword(tester, testPassword);
    expect(find.text('Yeni şifren eskisiyle aynı olamaz.'), findsOneWidget);
    expect(find.text('Son harcamalar'), findsNothing);

    // Another password still works after the error.
    await setPassword(tester, 'yeni-sifre');
    expect(find.text('Merhaba, Majed'), findsOneWidget);
  });

  testWidgets('Back after the code signs out and starts over', (tester) async {
    final backend = await openReset(tester);
    await toPasswordStep(tester);
    expect(backend.auth.currentUser, isNotNull); // the recovery session

    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Şifreni sıfırla'), findsOneWidget);
    expect(backend.auth.currentUser, isNull);

    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
  });
}
