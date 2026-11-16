import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/splash/presentation/splash_screen.dart';
import 'package:mobile/features/splash/presentation/widgets/split_receipts.dart';

import 'helpers/pump_app.dart';

void main() {
  double progress(WidgetTester tester) =>
      tester.widget<SplitReceipts>(find.byType(SplitReceipts)).progress;

  testWidgets('shows the wordmark, tagline, 3 receipts and the dots', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Payım'), findsOneWidget);
    expect(find.text('Her fişte herkesin payı belli.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SplitReceipts),
        matching: find.byType(CustomPaint),
      ),
      findsNWidgets(3),
    );

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('side receipts slide out in about 600 ms', (tester) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    expect(progress(tester), 0);

    // The animation starts after the first frame; this next frame gives it
    // its start time (on a phone, frames come every ~16 ms).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(progress(tester), greaterThan(0));

    await tester.pump(const Duration(milliseconds: 300));
    expect(progress(tester), 1);

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('signed out: Onboarding after 1.8 s, not before', (tester) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    expect(SplashScreen.totalDuration, const Duration(milliseconds: 1800));

    // The countdown starts after the first frame (pumpApp renders it).
    const almost = Duration(milliseconds: 1700);
    await tester.pump(almost);
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(SplashScreen.totalDuration - almost);
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Başlayalım'), findsOneWidget);
  });

  testWidgets('signed in: Home after 1.8 s', (tester) async {
    await pumpApp(tester, skipSplash: false);

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Merhaba, Majed'), findsOneWidget);
  });
}
