import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/splash/presentation/splash_geometry.dart';
import 'package:mobile/features/splash/presentation/splash_screen.dart';

import 'helpers/pump_app.dart';

void main() {
  const nativeImage = ValueKey('splash-native-image');
  const middleReceipt = ValueKey('splash-middle-receipt');

  /// The geometry the splash itself uses on the test screen.
  SplashGeometry geometryOf(WidgetTester tester) {
    final context = tester.element(find.byType(SplashScreen));
    return SplashGeometry(
      screenSize: MediaQuery.sizeOf(context),
      padding: MediaQuery.paddingOf(context),
    );
  }

  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widget<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)).first,
      )
      .opacity;

  /// Opacity of the PNG / drawn receipt (the Opacity just inside the
  /// Positioned with [key]).
  double layerOpacity(WidgetTester tester, Key key) => tester
      .widget<Opacity>(
        find.descendant(of: find.byKey(key), matching: find.byType(Opacity)),
      )
      .opacity;

  /// Rects match to a hundredth of a dp (they are computed with doubles).
  void expectRect(Rect actual, Rect expected) {
    for (final (a, e) in [
      (actual.left, expected.left),
      (actual.top, expected.top),
      (actual.width, expected.width),
      (actual.height, expected.height),
    ]) {
      expect(a, closeTo(e, 0.01));
    }
  }

  /// Starts the animation (it begins after the first frame; this frame gives
  /// it a start time — on a phone frames come every ~16 ms).
  Future<void> startAnimation(WidgetTester tester) => tester.pump();

  testWidgets('first frame looks like the native splash', (tester) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    final g = geometryOf(tester);

    // The native PNG at the native size and position, fully visible.
    expectRect(tester.getRect(find.byKey(nativeImage)), g.nativeImageRect);
    expect(layerOpacity(tester, nativeImage), 1);
    expect(layerOpacity(tester, middleReceipt), 0);

    // Nothing else visible yet.
    expect(opacityOf(tester, find.text('Payım')), 0);
    expect(opacityOf(tester, find.text('Her fişte herkesin payı belli.')), 0);

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('after 900 ms it is the SplashB layout', (tester) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    final g = geometryOf(tester);

    await startAnimation(tester);
    await tester.pump(SplashScreen.animationDuration);

    expect(layerOpacity(tester, nativeImage), 0);
    expect(layerOpacity(tester, middleReceipt), 1);
    expectRect(tester.getRect(find.byKey(middleReceipt)), g.finalBodyRect);
    expect(opacityOf(tester, find.text('Payım')), 1);
    expect(opacityOf(tester, find.text('Her fişte herkesin payı belli.')), 1);

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('halfway, the receipt is between start and end', (tester) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    final g = geometryOf(tester);

    await startAnimation(tester);
    await tester.pump(const Duration(milliseconds: 250));

    final top = tester.getRect(find.byKey(middleReceipt)).top;
    final (startTop, endTop) = (g.nativeBodyRect.top, g.finalBodyRect.top);
    expect(top, lessThan(startTop > endTop ? startTop : endTop));
    expect(top, greaterThan(startTop > endTop ? endTop : startTop));

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();
  });

  testWidgets('signed out: fades to Onboarding after 1.8 s, not before', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false, skipSplash: false);
    expect(SplashScreen.totalDuration, const Duration(milliseconds: 1800));

    const almost = Duration(milliseconds: 1700);
    await tester.pump(almost);
    expect(find.text('Başlayalım'), findsNothing);

    await tester.pump(SplashScreen.totalDuration - almost);
    // Halfway through the 400 ms fade, Onboarding is partly visible.
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Başlayalım'), findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('Başlayalım'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('signed in: Home after 1.8 s', (tester) async {
    await pumpApp(tester, skipSplash: false);

    await tester.pump(SplashScreen.totalDuration);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Merhaba, Majed'), findsOneWidget);
  });
}
