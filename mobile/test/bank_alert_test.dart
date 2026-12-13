import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/user_avatar.dart';
import 'package:mobile/features/bank/data/sms_source.dart';
import 'package:mobile/features/bank/presentation/bank_alert_screen.dart';
import 'package:mobile/features/profile/presentation/profile_screen.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';
import 'sms_parser_test.dart' show ziraatHavale, ziraatOtp;

void main() {
  RawSms sms(String body, {String? sender = 'ZIRAATBANK'}) =>
      RawSms(body: body, sender: sender, receivedAt: DateTime.now());

  /// A Ziraat online-payment SMS for another merchant and amount.
  String otpFor(String merchant, String amount) =>
      '$merchant isyerinden 09.12.2026 10:15 tarihli ${amount}TL '
      'harcamaniz icin sifre:123456 Referans:99887766.Lutfen sifreyi '
      'kimseyle paylasmayin B001';

  /// Reading is on and allowed; the inbox has the user's two Ziraat
  /// messages, the OTP one twice.
  FakeBackend readingBackend() {
    // December 2026, the SMS's month: Kaydet doesn't ask about a past
    // month (task 41) whatever day the tests run.
    final backend = FakeBackend()..clock = () => DateTime(2026, 12, 13, 12);
    backend.profiles.rows[testUserId] = backend.profiles.rows[testUserId]!
        .copyWith(bankReadingEnabled: true);
    backend.sms.permission = SmsPermission.granted;
    backend.sms.inbox.addAll([
      sms(ziraatOtp),
      sms(ziraatHavale),
      sms(ziraatOtp),
    ]);
    return backend;
  }

  Finder inBankAlert(Finder finder) =>
      find.descendant(of: find.byType(BankAlertScreen), matching: finder);

  Future<void> openFromHome(WidgetTester tester) async {
    await tester.tap(find.textContaining('onay bekliyor'));
    await tester.pumpAndSettle();
  }

  Future<void> openProfile(WidgetTester tester) async {
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
  }

  Future<void> openFromProfile(WidgetTester tester) async {
    await openProfile(tester);
    final row = find.text('Banka harcamaları');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('inbox: the OTP SMS once, the havale never', (tester) async {
    final backend = readingBackend();
    await pumpApp(tester, backend: backend);

    // Home tells about it.
    expect(find.text('1 banka harcaması onay bekliyor'), findsOneWidget);
    await openFromHome(tester);

    expect(inBankAlert(find.text('Kent Kart Isletme')), findsOneWidget);
    expect(inBankAlert(find.text('₺105')), findsOneWidget);
    expect(find.text('Online ödeme (onay kodu)'), findsOneWidget);
    expect(find.textContaining('Ziraat Bankası'), findsOneWidget);
    expect(find.text('Önerilen: Ulaşım'), findsOneWidget);
    expect(backend.bank.of(testUserId), hasLength(1));
  });

  testWidgets('the same SMS arriving again adds nothing; a new one adds', (
    tester,
  ) async {
    final backend = readingBackend();
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    backend.sms.receive(sms(ziraatOtp));
    await tester.pumpAndSettle();
    expect(backend.bank.of(testUserId), hasLength(1));

    backend.sms.receive(sms(otpFor('STARBUCKS KADIKOY', '85,50')));
    await tester.pumpAndSettle();
    expect(backend.bank.of(testUserId), hasLength(2));
    expect(inBankAlert(find.text('Starbucks Kadikoy')), findsOneWidget);
  });

  testWidgets('Kaydet → a bank expense; the card goes', (tester) async {
    final backend = readingBackend();
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    // The sheet: Ulaşım is suggested for Kent Kart.
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
    await tester.pumpAndSettle();

    expect(find.text('Harcama kaydedildi · Ulaşım · ₺105'), findsOneWidget);
    expect(find.text('Yeni banka harcaması yok'), findsOneWidget);
    final saved = backend.expenses
        .of(testUserId)
        .where((e) => e.title == 'Kent Kart Isletme')
        .single;
    expect(saved.source, ExpenseSource.bank);
    expect(saved.amountKurus, 10500);
    expect(saved.category, ExpenseCategory.ulasim);
    expect(saved.date, DateTime(2026, 12, 8, 15, 58));
    expect(backend.bank.of(testUserId).single.status, 'added');
  });

  testWidgets('an SMS from a past month asks; Bu aya kaydet counts today', (
    tester,
  ) async {
    final backend = readingBackend()..clock = () => DateTime(2027, 1, 4, 9);
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
    await tester.pumpAndSettle();
    expect(find.text('Bu harcama 8 Aralık 2026 tarihli.'), findsOneWidget);
    await tester.tap(find.text('Bu aya kaydet'));
    await tester.pumpAndSettle();

    final saved = backend.expenses
        .of(testUserId)
        .where((e) => e.title == 'Kent Kart Isletme')
        .single;
    expect(saved.date, DateTime(2027, 1, 4, 9));
  });

  testWidgets('Kaydet as Ortak → a group expense', (tester) async {
    final backend = readingBackend();
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ortak ev'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yurt · Oda 204'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
    await tester.pumpAndSettle();

    final group = backend.expenses.groupRows.last;
    expect(group.expense.groupId, 'group-yurt');
    expect(group.expense.amountKurus, 10500);
    expect(group.expense.source, ExpenseSource.bank);
    expect(backend.bank.of(testUserId).single.status, 'added');
  });

  group('the same amount on the same day already saved', () {
    FakeBackend withExisting() {
      final backend = readingBackend();
      backend.expenses
          .of(testUserId)
          .add(
            Expense(
              id: 'kent-kart-manual',
              title: 'Kent kart dolum',
              amountKurus: 10500,
              category: ExpenseCategory.ulasim,
              date: DateTime(2026, 12, 8, 16),
              owner: ExpenseOwner.me,
              source: ExpenseSource.manual,
            ),
          );
      return backend;
    }

    testWidgets('"Aynı harcama, birleştir" → merged, no new expense', (
      tester,
    ) async {
      final backend = withExisting();
      await pumpApp(tester, backend: backend);
      await openFromHome(tester);
      final before = backend.expenses.of(testUserId).length;

      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu harcama zaten kayıtlı olabilir'), findsOneWidget);
      expect(find.text('Kent kart dolum · 16:00'), findsOneWidget);
      await tester.tap(find.text('Aynı harcama, birleştir'));
      await tester.pumpAndSettle();

      expect(backend.expenses.of(testUserId).length, before);
      final row = backend.bank.of(testUserId).single;
      expect(row.status, 'merged');
      expect(row.expenseId, 'kent-kart-manual');
      expect(find.text('Yeni banka harcaması yok'), findsOneWidget);
    });

    testWidgets('"Farklı harcama, ayrı ekle" → the Kaydet sheet', (
      tester,
    ) async {
      final backend = withExisting();
      await pumpApp(tester, backend: backend);
      await openFromHome(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Farklı harcama, ayrı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
      await tester.pumpAndSettle();

      expect(backend.bank.of(testUserId).single.status, 'added');
      expect(
        backend.expenses
            .of(testUserId)
            .where((e) => e.amountKurus == 10500)
            .length,
        2,
      );
    });
  });

  testWidgets('Yoksay → gone, and the same SMS never comes back', (
    tester,
  ) async {
    final backend = readingBackend();
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    await tester.tap(find.text('Yoksay'));
    await tester.pumpAndSettle();
    expect(backend.bank.of(testUserId).single.status, 'ignored');
    expect(find.text('Yeni banka harcaması yok'), findsOneWidget);

    backend.sms.receive(sms(ziraatOtp));
    await tester.pumpAndSettle();
    expect(find.text('Yeni banka harcaması yok'), findsOneWidget);
    expect(backend.bank.of(testUserId), hasLength(1));
  });

  testWidgets('SMS yapıştır: a purchase is added, a havale is explained', (
    tester,
  ) async {
    // Reading off (the default) and not Android: pasting still works.
    final backend = await pumpApp(tester);
    await openFromProfile(tester);
    expect(find.textContaining('SMS yapıştır" ile'), findsOneWidget);

    await tester.tap(find.text('SMS yapıştır'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ziraatHavale);
    await tester.tap(find.text('Oku'));
    await tester.pumpAndSettle();
    expect(
      find.text('Havale/EFT ve gelen para mesajları şimdilik eklenmiyor.'),
      findsOneWidget,
    );
    // The pasted text is cleared right after reading.
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await tester.enterText(find.byType(TextField), ziraatOtp);
    await tester.tap(find.text('Oku'));
    await tester.pumpAndSettle();
    expect(find.text('Harcama bulundu ve listeye eklendi.'), findsOneWidget);
    expect(inBankAlert(find.text('Kent Kart Isletme')), findsOneWidget);
    expect(backend.bank.of(testUserId), hasLength(1));
  });

  group('permission', () {
    Future<void> tapBankSwitch(WidgetTester tester) async {
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
    }

    testWidgets('denied: switch stays off, a message, paste still works', (
      tester,
    ) async {
      final backend = FakeBackend();
      backend.sms
        ..permission = SmsPermission.denied
        ..requestAnswer = SmsPermission.denied;
      await pumpApp(tester, backend: backend);
      await openProfile(tester);

      await tapBankSwitch(tester);
      // The explanation comes before Android's dialog.
      expect(find.text(bankPermissionExplanation), findsOneWidget);
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(backend.sms.requests, 1);
      expect(find.text(bankPermissionDeniedMessage), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
      expect(backend.profiles.rows[testUserId]!.bankReadingEnabled, isFalse);
    });

    testWidgets('"Vazgeç" on the explanation asks nothing', (tester) async {
      final backend = FakeBackend();
      backend.sms.permission = SmsPermission.denied;
      await pumpApp(tester, backend: backend);
      await openProfile(tester);

      await tapBankSwitch(tester);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(backend.sms.requests, 0);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    });

    testWidgets('allowed: switch on, the inbox is read', (tester) async {
      final backend = FakeBackend();
      backend.sms
        ..permission = SmsPermission.denied
        ..requestAnswer = SmsPermission.granted
        ..inbox.add(sms(ziraatOtp));
      await pumpApp(tester, backend: backend);
      await openProfile(tester);

      await tapBankSwitch(tester);
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      expect(backend.profiles.rows[testUserId]!.bankReadingEnabled, isTrue);
      expect(backend.bank.of(testUserId), hasLength(1));
      expect(find.text('1 bekliyor'), findsOneWidget);
    });

    testWidgets('"don\'t ask again": offers Android settings', (tester) async {
      final backend = FakeBackend();
      backend.sms.permission = SmsPermission.permanentlyDenied;
      await pumpApp(tester, backend: backend);
      await openProfile(tester);

      await tapBankSwitch(tester);
      await tester.tap(find.text('Ayarları aç'));
      await tester.pumpAndSettle();
      expect(backend.sms.settingsOpened, 1);
      expect(backend.sms.requests, 0);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    });
  });

  testWidgets('a purchase over ₺20.000 asks "Tutarı kontrol et"', (
    tester,
  ) async {
    final backend = readingBackend();
    backend.sms.inbox
      ..clear()
      ..add(sms(otpFor('APPLE STORE', '25.000,00')));
    await pumpApp(tester, backend: backend);
    await openFromHome(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
    await tester.pumpAndSettle();
    expect(find.text('Tutarı kontrol et'), findsOneWidget);
    await tester.tap(find.text('Düzelt'));
    await tester.pumpAndSettle();
    expect(
      backend.expenses.of(testUserId).where((e) => e.title == 'Apple Store'),
      isEmpty,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Kaydet'));
    await tester.pumpAndSettle();
    expect(
      backend.expenses
          .of(testUserId)
          .where((e) => e.title == 'Apple Store')
          .single
          .amountKurus,
      2500000,
    );
  });
}
