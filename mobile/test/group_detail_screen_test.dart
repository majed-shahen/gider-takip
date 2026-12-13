import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/date_format.dart';
import 'package:mobile/features/groups/data/groups_repository.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Opens Ortak Ev and then the group called [name].
  Future<FakeBackend> openGroup(
    WidgetTester tester,
    String name, {
    FakeBackend? backend,
  }) async {
    final fake = await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Ortak Ev'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    return fake;
  }

  Finder rich(String text) => find.text(text, findRichText: true);

  /// Scrolls until [finder] is built, then fully on screen (so a tap hits).
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the mockup: balance, settle-up rows, who paid', (
    tester,
  ) async {
    await openGroup(tester, 'Kuzeykent Evi');
    final month = trMonthName(DateTime.now());

    expect(find.text('Toplamda sana borçlular'), findsOneWidget);
    expect(find.text('₺415,00'), findsOneWidget);
    expect(
      find.text('$month ortak harcama: ₺10.940 · senin payın ₺3.646,67'),
      findsOneWidget,
    );
    expect(rich('Ahmet → sana ₺275'), findsOneWidget);
    expect(rich('Yusuf → sana ₺140'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Ödendi'), findsNWidgets(2));

    expect(find.text('Kim ne kadar ödedi?'), findsOneWidget);
    expect(find.text('₺4.062'), findsOneWidget);
    expect(find.text('₺3.372'), findsOneWidget);
    expect(find.text('₺3.506'), findsOneWidget);
  });

  testWidgets('"Ödendi" records the payment and updates the balances', (
    tester,
  ) async {
    final fake = await openGroup(tester, 'Kuzeykent Evi');

    await tester.tap(find.widgetWithText(OutlinedButton, 'Ödendi').first);
    await tester.pumpAndSettle();
    expect(find.text("Ahmet sana ₺275 ödedi mi?"), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Ödendi'));
    await tester.pumpAndSettle();

    expect(fake.groups.settlements.single, (
      groupId: 'group-kuzeykent',
      from: 'user-ahmet',
      to: testUserId,
      amount: 27500,
    ));
    expect(find.text('Ahmet ile hesaplaştınız: ₺275'), findsOneWidget);
    expect(rich('Ahmet → sana ₺275'), findsNothing);
    expect(find.text('₺140,00'), findsOneWidget);
  });

  testWidgets('"Vazgeç" records nothing', (tester) async {
    final fake = await openGroup(tester, 'Kuzeykent Evi');

    await tester.tap(find.widgetWithText(OutlinedButton, 'Ödendi').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(fake.groups.settlements, isEmpty);
    expect(rich('Ahmet → sana ₺275'), findsOneWidget);
  });

  testWidgets('what I owe: no "Ödendi" for me, the receiver confirms it', (
    tester,
  ) async {
    await openGroup(tester, 'Yurt · Oda 204');

    expect(find.text('Toplamda borcun'), findsOneWidget);
    expect(find.text('₺120,00'), findsOneWidget);
    expect(rich('Sen → Elif ₺120'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Ödendi'), findsNothing);
  });

  testWidgets('leaving with a balance: told to settle first, nothing sent', (
    tester,
  ) async {
    await openGroup(tester, 'Yurt · Oda 204');

    await scrollTo(tester, find.text('Gruptan ayrıl'));
    await tester.tap(find.text('Gruptan ayrıl'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(settleBeforeLeavingMessage), findsOneWidget);
  });

  testWidgets('leaving when settled: confirm, then back to the list', (
    tester,
  ) async {
    final backend = FakeBackend();
    final kuzeykent = backend.groups.groups.first;
    kuzeykent.nets.updateAll((_, _) => 0);
    await openGroup(tester, 'Kuzeykent Evi', backend: backend);

    expect(find.text('Hesaplar denk'), findsOneWidget);
    expect(find.text('Herkes denk, ödenecek borç yok.'), findsOneWidget);

    await scrollTo(tester, find.text('Gruptan ayrıl'));
    await tester.tap(find.text('Gruptan ayrıl'));
    await tester.pumpAndSettle();
    // I'm the owner: ownership moves to the next member.
    expect(
      find.text('Grup yöneticiliği Ahmet adlı üyeye geçer.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Ayrıl'));
    await tester.pumpAndSettle();

    expect(find.text('Kuzeykent Evi grubundan ayrıldın.'), findsOneWidget);
    expect(find.text('Grupların'), findsOneWidget);
    expect(find.text('Kuzeykent Evi'), findsNothing);
    expect(kuzeykent.members[1].isOwner, isTrue); // Ahmet
  });

  testWidgets('the owner removes a member; their debt stays and can be paid', (
    tester,
  ) async {
    final fake = await openGroup(tester, 'Kuzeykent Evi');

    final remove = find.byTooltip('Yusuf adlı üyeyi çıkar');
    await scrollTo(tester, remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Yusuf gruptan çıkarılsın mı?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Çıkar'));
    await tester.pumpAndSettle();

    expect(find.text('Yusuf gruptan çıkarıldı.'), findsOneWidget);
    expect(remove, findsNothing);
    await tester.scrollUntilVisible(
      rich('Yusuf (ayrıldı) → sana ₺140'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    // 0011: a payment with a member who left is accepted, so Yusuf's row
    // keeps its "Ödendi" (next to Ahmet's).
    final paid = find.widgetWithText(OutlinedButton, 'Ödendi');
    expect(paid, findsNWidgets(2));
    await tester.tap(paid.last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Ödendi'));
    await tester.pumpAndSettle();

    expect(fake.groups.settlements.single, (
      groupId: 'group-kuzeykent',
      from: 'user-yusuf',
      to: testUserId,
      amount: 14000,
    ));
    expect(rich('Yusuf (ayrıldı) → sana ₺140'), findsNothing);
  });

  testWidgets('a member who is not the owner cannot remove anyone', (
    tester,
  ) async {
    await openGroup(tester, 'Yurt · Oda 204');

    await scrollTo(tester, find.text('Gruptan ayrıl'));
    expect(find.text('Majed (sen)'), findsOneWidget);
    expect(find.text('Kurucu'), findsOneWidget); // Elif
    expect(find.byIcon(Icons.person_remove_outlined), findsNothing);
  });

  testWidgets('"Üye davet et" shows the invite code', (tester) async {
    await openGroup(tester, 'Kuzeykent Evi');

    await tester.tap(find.byTooltip('Üye davet et'));
    await tester.pumpAndSettle();

    expect(find.text('K7M2QX'), findsOneWidget);
    expect(find.text('Kopyala'), findsOneWidget);
    expect(find.text('Paylaş'), findsOneWidget);
  });
}
