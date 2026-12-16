import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/router/app_routes.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/groups/data/approval.dart';
import 'package:mobile/features/groups/data/ledger.dart';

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
    await tester.tap(find.text('Ortak Ev').last);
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
    final fake = await openLedger(tester, 'Kuzeykent Evi', 'Alacağın +₺275');

    expect(find.text('Hesap defteri'), findsOneWidget);
    expect(find.text('Alacağın +₺275'), findsOneWidget);
    expect(find.text('Migros'), findsOneWidget);

    await tester.tap(find.byTooltip('Ödendi olarak işaretle'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap kapandı'), findsOneWidget);
    expect(find.byTooltip('Ödenmedi olarak işaretle'), findsOneWidget);
    // The paid (dimmed) line keeps its sign.
    expect(find.text('+₺275,00'), findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('Migros'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, lessThan(1));
    final kuzeykent = fake.groups.groups.first;
    expect(kuzeykent.nets[testUserId], 14000); // only Yusuf's ₺140 left
  });

  testWidgets('the debtor cannot tick their own line', (tester) async {
    await openLedger(tester, 'Yurt · Oda 204', 'Borcun −₺120');

    expect(find.text('Borcun −₺120'), findsOneWidget);
    expect(find.text('−₺120,00'), findsOneWidget); // the real minus sign
    final tick = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.radio_button_unchecked),
    );
    expect(tick.onPressed, isNull);
  });

  testWidgets('task 45: a line waiting for approval has a grey, disabled ✓', (
    tester,
  ) async {
    final fake = FakeBackend();
    final ledger = fake.groups.groups.first.ledger;
    final migros = ledger.first;
    ledger[0] = LedgerLine(
      key: migros.key,
      kind: migros.kind,
      date: migros.date,
      label: migros.label,
      amountKurus: migros.amountKurus,
      creditorId: migros.creditorId,
      debtorId: migros.debtorId,
      paid: false,
      expenseId: migros.expenseId,
      part: migros.part,
      createdBy: migros.creditorId,
      approval: ApprovalState.pending,
    );
    await pumpApp(tester, backend: fake);
    // A pending line doesn't count, so the pair row no longer shows ₺275.
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(AppRoutes.ledgerPath('group-kuzeykent', 'user-ahmet'));
    await tester.pumpAndSettle();

    final tick = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Onaydan sonra işaretlenebilir'),
        matching: find.byType(IconButton),
      ),
    );
    expect(tick.onPressed, isNull);
    expect(tick.disabledColor, AppColors.inputBorder);
  });

  testWidgets('"Satır ekle": "Ben ona borçluyum" adds a red line', (
    tester,
  ) async {
    await openLedger(tester, 'Kuzeykent Evi', 'Alacağın +₺275');

    await tester.tap(find.text('Satır ekle'));
    await tester.pumpAndSettle();
    await enterAmount(tester, '50');
    await tester.tap(find.text('Ben ona borçluyum'));
    await tester.enterText(find.widgetWithText(TextField, 'Not'), 'Çay');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Çay'), findsOneWidget);
    expect(find.text('Alacağın +₺225'), findsOneWidget);
  });
}
