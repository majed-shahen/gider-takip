import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Ortak Ev → [group] → the Hesap defteri row showing [balance].
  Future<FakeBackend> openLedger(
    WidgetTester tester,
    String group,
    String balance,
  ) async {
    final fake = await pumpApp(tester);
    await tester.tap(find.text('Ortak Ev'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(group));
    await tester.pumpAndSettle();
    await tester.tap(find.text(balance));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('the creditor ticks a line paid: dimmed, balance closed', (
    tester,
  ) async {
    final fake = await openLedger(tester, 'Kuzeykent Evi', 'sana ₺275');

    expect(find.text('Hesap defteri'), findsOneWidget);
    expect(find.text('sana ₺275'), findsOneWidget);
    expect(find.text('Migros'), findsOneWidget);

    await tester.tap(find.byTooltip('Ödendi olarak işaretle'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap kapandı'), findsOneWidget);
    expect(find.byTooltip('Ödenmedi yap'), findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('Migros'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, lessThan(1));
    final kuzeykent = fake.groups.groups.first;
    expect(kuzeykent.nets[testUserId], 14000); // only Yusuf's ₺140 left
  });

  testWidgets('the debtor cannot tick their own line', (tester) async {
    await openLedger(tester, 'Yurt · Oda 204', 'senden ₺120');

    expect(find.text('senden ₺120'), findsOneWidget);
    final tick = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.radio_button_unchecked),
    );
    expect(tick.onPressed, isNull);
  });

  testWidgets('"Satır ekle": "Ben ona borçluyum" adds a red line', (
    tester,
  ) async {
    await openLedger(tester, 'Kuzeykent Evi', 'sana ₺275');

    await tester.tap(find.text('Satır ekle'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '50');
    await tester.tap(find.text('Ben ona borçluyum'));
    await tester.enterText(find.widgetWithText(TextField, 'Not'), 'Çay');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Çay'), findsOneWidget);
    expect(find.text('sana ₺225'), findsOneWidget);
  });
}
