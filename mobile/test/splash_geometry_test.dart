import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/splash/presentation/splash_geometry.dart';

void main() {
  // The developer's phone: 1080×2400 px at 440 dpi → 2.75 px per dp.
  const phone = Size(1080 / 2.75, 2400 / 2.75); // 392.7 × 872.7 dp
  const insets = EdgeInsets.only(top: 32, bottom: 16);

  test('native image: 240 dp square at the screen center', () {
    final g = SplashGeometry(screenSize: phone, padding: insets);

    expect(SplashGeometry.nativeScale, closeTo(0.2083, 0.0001));
    expect(g.nativeImageRect.size, const Size(240, 240));
    expect(g.nativeImageRect.center.dx, closeTo(phone.width / 2, 0.001));
    expect(g.nativeImageRect.center.dy, closeTo(phone.height / 2, 0.001));
  });

  test('native receipt body: 54.2 × 86.3 dp, top-left (−35.8, −45.8) '
      'from the center', () {
    final g = SplashGeometry(screenSize: phone, padding: insets);
    final body = g.nativeBodyRect;
    final center = phone.center(Offset.zero);

    expect(body.width, closeTo(54.2, 0.1));
    expect(body.height, closeTo(86.3, 0.1));
    expect(body.left - center.dx, closeTo(-35.8, 0.1));
    expect(body.top - center.dy, closeTo(-45.8, 0.1));
  });

  test('final layout: full size on the phone, middle receipt in the box', () {
    final g = SplashGeometry(screenSize: phone, padding: insets);
    final box = g.receiptsBoxRect;
    final middle = g.finalBodyRect;

    expect(g.receiptsScale, 1);
    expect(box.size, const Size(300, 230));
    expect(box.center.dx, closeTo(phone.width / 2, 0.001));
    expect(middle.size, const Size(90, 170));
    expect(box.contains(middle.topLeft), isTrue);
    expect(box.contains(middle.bottomRight - const Offset(1, 1)), isTrue);
    // Text below the receipts, dots below the text.
    expect(g.wordmarkTop, box.bottom + 40);
    expect(g.taglineTop, g.wordmarkTop + 52);
    expect(g.dotsTop, greaterThan(g.taglineTop + 19.5));
  });

  test('narrow screens scale the receipts down', () {
    final g = SplashGeometry(
      screenSize: const Size(320, 640),
      padding: EdgeInsets.zero,
    );
    expect(g.receiptsScale, closeTo((320 - 56) / 300, 0.0001));
    expect(g.receiptsBoxRect.width, closeTo(264, 0.001));
  });
}
