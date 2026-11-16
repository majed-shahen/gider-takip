import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  double dotWidth(WidgetTester tester, int i) =>
      tester.getSize(find.byKey(ValueKey('dot-$i'))).width;

  testWidgets('signed out, the app starts on Onboarding', (tester) async {
    await pumpApp(tester, signedIn: false);

    expect(find.text('Gider Takip'), findsOneWidget);
    expect(find.text('Fişini çek, gerisini biz halledelim'), findsOneWidget);
    expect(dotWidth(tester, 0), 24);
    expect(dotWidth(tester, 1), 8);
  });

  testWidgets('Başlayalım goes through the slides, then opens Login', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: false);

    await tester.tap(find.text('Başlayalım'));
    await tester.pumpAndSettle();
    expect(find.text('Maaşını gir, ne kadar kaldığını gör'), findsOneWidget);
    expect(dotWidth(tester, 1), 24);
    expect(dotWidth(tester, 0), 8);

    await tester.tap(find.text('Başlayalım'));
    await tester.pumpAndSettle();
    expect(find.text('Ev arkadaşlarınla masrafları adil böl'), findsOneWidget);
    expect(dotWidth(tester, 2), 24);

    await tester.tap(find.text('Başlayalım'));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);

    // Login was pushed, so Back returns to Onboarding.
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.text('Başlayalım'), findsOneWidget);
  });

  testWidgets('"Zaten hesabım var" opens Login', (tester) async {
    await pumpApp(tester, signedIn: false);

    await tester.tap(find.text('Zaten hesabım var'));
    await tester.pumpAndSettle();

    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
  });
}
