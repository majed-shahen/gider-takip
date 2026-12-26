import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

// Task 48: "Confirm email" on, the account is confirmed with a 6-digit code.
void main() {
  Finder field(String hint) => find.widgetWithText(TextFormField, hint);
  Finder codeField() => field('6 haneli kod');

  Future<FakeBackend> openLogin(WidgetTester tester) async {
    final backend = await pumpApp(
      tester,
      backend: FakeBackend(signedIn: false, confirmEmail: true),
    );
    await tester.tap(find.text('Zaten hesabım var'));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> register(WidgetTester tester, String email) async {
    await tester.tap(find.text('Kayıt ol'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Adın'), 'Elif');
    await tester.enterText(field('ornek@mail.com'), email);
    await tester.enterText(field('En az 6 karakter'), 'secret1');
    await tester.enterText(field('••••••••'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.pumpAndSettle();
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(codeField(), code);
    await tester.tap(find.text('Doğrula'));
    await tester.pumpAndSettle();
  }

  testWidgets('sign-up → code screen; a wrong code is refused, the right '
      'one opens Home', (tester) async {
    final backend = await openLogin(tester);
    await register(tester, 'elif@mail.com');

    expect(find.text('E-postanı doğrula'), findsOneWidget);
    expect(find.textContaining('elif@mail.com'), findsOneWidget);
    expect(backend.auth.signupCodesSent, 1);
    expect(find.text('Son harcamalar'), findsNothing);

    // The form checks the format first.
    await enterCode(tester, '12');
    expect(find.text('6 haneli kodu gir'), findsOneWidget);

    await enterCode(tester, '000000');
    expect(
      find.text(
        'Kod hatalı ya da süresi dolmuş. Kontrol et veya yeni kod iste.',
      ),
      findsOneWidget,
    );
    expect(backend.auth.isConfirmed('elif@mail.com'), isFalse);

    await enterCode(tester, fakeOtpCode);
    expect(find.text('Merhaba, Elif'), findsOneWidget);
    expect(backend.auth.isConfirmed('elif@mail.com'), isTrue);
  });

  testWidgets('"Kodu tekrar gönder" waits 60 s, then sends a new code', (
    tester,
  ) async {
    final backend = await openLogin(tester);
    await register(tester, 'elif@mail.com');

    expect(find.text('Tekrar gönder (1:00)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tekrar gönder (0:59)'), findsOneWidget);

    await tester.pump(const Duration(seconds: 59));
    await tester.tap(find.text('Kodu tekrar gönder'));
    await tester.pump();
    expect(backend.auth.signupCodesSent, 2);
    expect(find.text('Yeni kod gönderildi.'), findsOneWidget);
    // The countdown starts again.
    expect(find.text('Tekrar gönder (1:00)'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 61));
  });

  testWidgets('login with an unconfirmed email sends a code and opens the '
      'code screen', (tester) async {
    final backend = await openLogin(tester);
    backend.auth.addUnconfirmed('elif@mail.com', 'secret1');

    await tester.enterText(field('ornek@mail.com'), 'elif@mail.com');
    await tester.enterText(field('••••••••'), 'secret1');
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();

    expect(find.text('E-postanı doğrula'), findsOneWidget);
    expect(backend.auth.signupCodesSent, 1);

    await enterCode(tester, fakeOtpCode);
    expect(find.text('Merhaba, Elif'), findsOneWidget);
  });

  testWidgets('Back on the code screen returns to Giriş, still signed out', (
    tester,
  ) async {
    final backend = await openLogin(tester);
    backend.auth.addUnconfirmed('elif@mail.com', 'secret1');
    await tester.enterText(field('ornek@mail.com'), 'elif@mail.com');
    await tester.enterText(field('••••••••'), 'secret1');
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
    expect(backend.auth.currentUser, isNull);
  });
}
