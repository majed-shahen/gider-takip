import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/core/config/brandfetch_config.dart';
import 'package:mobile/core/models/bill_type.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/expense_leading_tile.dart';

import 'helpers/pump_app.dart';

// The rule: logo → bill icon → receipt badge → category icon.
// No network: flutter_test fails every HTTP request.
void main() {
  Expense expense({
    String title = 'Kahve Dünyası',
    ExpenseSource source = ExpenseSource.receipt,
    ExpenseCategory category = ExpenseCategory.yemeIcme,
    String? badge,
    BillType? billType,
  }) => Expense(
    id: 'e1',
    title: title,
    amountKurus: 5000,
    category: category,
    date: DateTime(2026, 12, 1),
    owner: ExpenseOwner.me,
    source: source,
    badge: badge,
    billId: billType == null ? null : 'b1',
    billType: billType,
  );

  Future<void> pumpTile(
    WidgetTester tester,
    Expense e, {
    String? clientId,
  }) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [brandfetchClientIdProvider.overrideWithValue(clientId)],
        child: testMaterialApp(home: Scaffold(body: ExpenseLeadingTile(e))),
      ),
    );
  }

  testWidgets('1. known chain: its logo is requested', (tester) async {
    await pumpTile(
      tester,
      expense(title: 'BİM', badge: 'BİM', category: ExpenseCategory.market),
      clientId: 'test-client',
    );

    final image = tester.widget<Image>(find.byType(Image));
    final url =
        ((image.image as ResizeImage).imageProvider as NetworkImage).url;
    expect(Uri.parse(url).path, contains('/domain/bim.com.tr/'));
  });

  testWidgets('2. paid bill: the bill type icon, not its old badge', (
    tester,
  ) async {
    await pumpTile(
      tester,
      expense(
        title: 'Elektrik faturası',
        source: ExpenseSource.manual,
        category: ExpenseCategory.fatura,
        badge: 'El', // stored by older app versions
        billType: BillType.elektrik,
      ),
      clientId: 'test-client',
    );

    expect(find.byIcon(Icons.bolt_outlined), findsOneWidget);
    expect(find.text('El'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('each bill type has its Faturalar icon', (tester) async {
    for (final type in BillType.values) {
      await pumpTile(
        tester,
        expense(
          title: '${type.label} faturası',
          source: ExpenseSource.manual,
          category: ExpenseCategory.fatura,
          billType: type,
        ),
      );
      expect(find.byIcon(type.icon), findsOneWidget, reason: type.name);
    }
  });

  testWidgets('3. unknown receipt shop: its text badge', (tester) async {
    await pumpTile(tester, expense(badge: 'KAHV'), clientId: 'test-client');

    expect(find.text('KAHV'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('4. bank expense: the category icon, never the badge', (
    tester,
  ) async {
    await pumpTile(
      tester,
      expense(
        title: 'KAFE KAMPUS*IST',
        source: ExpenseSource.bank,
        badge: 'Kf',
      ),
    );

    expect(find.byIcon(ExpenseCategory.yemeIcme.icon), findsOneWidget);
    expect(find.text('Kf'), findsNothing);
  });

  testWidgets('4. manual expense: the category icon, even with a badge', (
    tester,
  ) async {
    await pumpTile(
      tester,
      expense(
        title: 'Otobüs',
        source: ExpenseSource.manual,
        category: ExpenseCategory.ulasim,
        badge: 'Ot',
      ),
    );

    expect(find.byIcon(ExpenseCategory.ulasim.icon), findsOneWidget);
    expect(find.text('Ot'), findsNothing);
  });

  testWidgets('receipt without a badge: the category icon', (tester) async {
    await pumpTile(tester, expense());

    expect(find.byIcon(ExpenseCategory.yemeIcme.icon), findsOneWidget);
  });
}
