import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/bill_type.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/expense_list_tile.dart';

import 'helpers/pump_app.dart';

/// The icon in the leading tile of the expense row titled [title].
Finder _rowIcon(String title, IconData icon) => find.descendant(
  of: find.widgetWithText(ExpenseListTile, title),
  matching: find.byIcon(icon),
);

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

  testWidgets('leading tiles: receipt badge, bill icon, bank category icon', (
    tester,
  ) async {
    await pumpApp(tester);

    // Receipt from a shop (no logo in tests: no Client ID): its badge.
    expect(find.text('ŞOK'), findsOneWidget);
    // Paid bill: the Elektrik bolt, as on Faturalar, not the old "El".
    expect(
      _rowIcon('Elektrik faturası', BillType.elektrik.icon),
      findsOneWidget,
    );
    expect(find.text('El'), findsNothing);
    // Bank expense: the category icon, never its badge ("Kf").
    expect(
      _rowIcon('Kafe Kampüs', ExpenseCategory.yemeIcme.icon),
      findsOneWidget,
    );
    expect(find.text('Kf'), findsNothing);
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
