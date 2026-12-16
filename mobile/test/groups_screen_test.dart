import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/core/utils/date_format.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';
import 'helpers/sample_groups.dart';

void main() {
  Future<FakeBackend> openGroups(
    WidgetTester tester, {
    FakeBackend? backend,
  }) async {
    final fake = await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Ortak Ev').last);
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('lists my groups like the mockup', (tester) async {
    await openGroups(tester);
    final month = trMonthName(DateTime.now());

    expect(
      find.text('Ev ve yurt arkadaşlarınla masrafları böl.'),
      findsOneWidget,
    );
    // Totals over both groups: owed ₺415 (Kuzeykent), owe ₺120 (Yurt).
    expect(find.text('Sana borçlu'), findsOneWidget);
    expect(find.text('₺415'), findsOneWidget);
    expect(find.text('Senin borcun'), findsOneWidget);
    expect(find.text('₺120'), findsOneWidget);

    expect(find.text('Kuzeykent Evi'), findsOneWidget);
    expect(find.text('3 kişi · $month: ₺10.940'), findsOneWidget);
    expect(find.text('+₺415'), findsOneWidget);
    expect(find.text('Majed, Ahmet, Yusuf'), findsOneWidget);

    expect(find.text('Yurt · Oda 204'), findsOneWidget);
    expect(find.text('2 kişi · $month: ₺1.380'), findsOneWidget);
    expect(find.text('-₺120'), findsOneWidget);

    // Not a member of Merkez Yurdu.
    expect(find.text('Merkez Yurdu'), findsNothing);
  });

  testWidgets('no groups: empty state with both buttons', (tester) async {
    final backend = FakeBackend();
    backend.groups.groups.clear();
    await openGroups(tester, backend: backend);

    expect(find.text('Henüz bir grubun yok'), findsOneWidget);
    expect(find.text('Sana borçlu'), findsNothing);
    expect(find.text('Grup oluştur'), findsOneWidget);
    expect(find.text('Kodla katıl'), findsOneWidget);
  });

  testWidgets('a failed load shows the error with "Tekrar dene"', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.groups.failNext = const SocketException('offline');
    await openGroups(tester, backend: backend);

    expect(find.text(networkErrorMessage), findsOneWidget);
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Kuzeykent Evi'), findsOneWidget);
  });

  testWidgets('create a group: its code is shown, copied and shared', (
    tester,
  ) async {
    final fake = await openGroups(tester);

    await tester.tap(find.text('Grup oluştur'));
    await tester.pumpAndSettle();
    Finder createButton() => find.widgetWithText(FilledButton, 'Oluştur');
    expect(tester.widget<FilledButton>(createButton()).enabled, isFalse);

    await tester.enterText(find.byType(TextField), '  Moda Evi ');
    await tester.pump();
    await tester.tap(createButton());
    await tester.pumpAndSettle();

    final code = FakeGroupsRepository.newCodes.first;
    expect(find.text('Moda Evi hazır'), findsOneWidget);
    expect(find.text(code), findsOneWidget);
    final created = fake.groups.groups.last;
    expect(created.name, 'Moda Evi');
    expect(created.members.single.isOwner, isTrue);

    // Kopyala → clipboard + SnackBar.
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.text('Kopyala'));
    await tester.pump();
    expect(copied, code);
    expect(find.text('Kod kopyalandı'), findsOneWidget);

    // Paylaş → the share sheet gets the invite message.
    await tester.tap(find.text('Paylaş'));
    await tester.pump();
    expect(fake.sharedTexts, [
      "Payım'da Moda Evi grubuna katıl. Davet kodu: $code",
    ]);

    // Tamam: the new group is in the list.
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(find.text('Moda Evi'), findsOneWidget);
    expect(find.text('Denk'), findsOneWidget);
  });

  testWidgets('a failed create keeps the sheet with the error', (tester) async {
    final fake = await openGroups(tester);
    await tester.tap(find.text('Grup oluştur'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Moda Evi');
    await tester.pump();
    fake.groups.failNext = const SocketException('offline');
    await tester.tap(find.widgetWithText(FilledButton, 'Oluştur'));
    await tester.pumpAndSettle();

    expect(find.text(networkErrorMessage), findsOneWidget);
    expect(find.text('Moda Evi'), findsOneWidget); // still typed
  });

  testWidgets('join: a wrong code shows the message', (tester) async {
    await openGroups(tester);
    await tester.tap(find.text('Kodla katıl'));
    await tester.pumpAndSettle();

    Finder joinButton() => find.widgetWithText(FilledButton, 'Katıl');
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    // Not 6 characters yet.
    expect(tester.widget<FilledButton>(joinButton()).enabled, isFalse);

    await tester.enterText(find.byType(TextField), 'zzzzzz');
    await tester.pump();
    expect(find.text('ZZZZZZ'), findsOneWidget); // upper-cased as typed
    await tester.tap(joinButton());
    await tester.pumpAndSettle();

    expect(
      find.text('Bu kodla açık bir grup bulunamadı. Kodu kontrol et.'),
      findsOneWidget,
    );
  });

  testWidgets('join with a code: the group appears with a SnackBar', (
    tester,
  ) async {
    final fake = await openGroups(tester);
    await tester.tap(find.text('Kodla katıl'));
    await tester.pumpAndSettle();

    // Typed in lower case with a space.
    await tester.enterText(find.byType(TextField), 'h3n b8w');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Katıl'));
    await tester.pumpAndSettle();

    // The group opens, with a SnackBar.
    expect(find.text('Merkez Yurdu grubuna katıldın'), findsOneWidget);
    expect(find.text('Merkez Yurdu'), findsOneWidget);
    expect(find.text('Üyeler'), findsOneWidget);
    expect(
      fake.groups.groups.last.members.map((m) => m.userId),
      contains(testUserId),
    );
    expect(sampleJoinCode, 'H3NB8W');
  });

  testWidgets('join a group you are already in: says so', (tester) async {
    await openGroups(tester);
    await tester.tap(find.text('Kodla katıl'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'K7M2QX');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Katıl'));
    await tester.pumpAndSettle();

    expect(find.text('Zaten Kuzeykent Evi grubundasın'), findsOneWidget);
  });

  testWidgets('tapping a group opens its page', (tester) async {
    await openGroups(tester);

    await tester.tap(find.text('Kuzeykent Evi'));
    await tester.pumpAndSettle();

    // The group page: its name in the header and the balance.
    expect(find.text('Toplamda sana borçlular'), findsOneWidget);
  });
}
