import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('shows greeting, balance and recent expenses', (tester) async {
    await pumpApp(tester);

    expect(find.text('Merhaba, Majed'), findsOneWidget);
    expect(find.text('₺8.320,00'), findsOneWidget);
    expect(find.text('₺22.000'), findsOneWidget);
    expect(find.text('₺13.680'), findsOneWidget);
    expect(find.text('ŞOK Market'), findsOneWidget);
    expect(find.text('Kafe Kampüs'), findsOneWidget);
    expect(find.text('Elektrik faturası'), findsOneWidget);
    expect(find.text('-₺183,40'), findsOneWidget);
  });

  testWidgets('"Fiş tara" opens the scan screen', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Fiş tara'));
    await tester.pumpAndSettle();

    expect(
      find.text('Fişi çerçevenin içine al. Tüm satırlar görünsün.'),
      findsOneWidget,
    );
  });

  testWidgets('"Tümü" switches to the history tab', (tester) async {
    await pumpApp(tester);

    await tester.ensureVisible(find.text('Tümü'));
    await tester.tap(find.text('Tümü'));
    await tester.pumpAndSettle();

    expect(find.text('Mağaza veya ürün ara'), findsOneWidget);
  });
}
