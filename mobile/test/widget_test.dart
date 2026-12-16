import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('App starts on Home with the bottom nav', (tester) async {
    await pumpApp(tester);

    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(find.text('Geçmiş'), findsOneWidget);
    expect(find.text('Ortak Ev'), findsNWidgets(2));
    expect(find.text('Rapor'), findsOneWidget);

    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Gider ekle'), findsOneWidget);
    expect(find.text('Rapor'), findsNothing);
  });
}
