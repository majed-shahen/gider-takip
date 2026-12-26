import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/l10n/app_language.dart';
import 'package:mobile/features/bank/background/bank_sms_background.dart';
import 'package:mobile/features/bank/data/sms_parser.dart';

import 'helpers/fake_notifications.dart';
import 'sms_parser_test.dart' show ziraatHavale, ziraatOtp;

/// The arguments BankSmsReceiver.kt passes: body, sender, time.
List<String> args(String body, {String sender = 'ZIRAAT'}) => [
  body,
  sender,
  DateTime(2026, 12, 8, 15, 58).millisecondsSinceEpoch.toString(),
];

/// A card purchase with a masked card, a balance and a limit in it.
const cardPurchase =
    '4543********1234 nolu kartinizla 12.12.2026 tarihinde MIGROS KADIKOY '
    "'den 250,75 TL harcama yapilmistir. Kullanilabilir limitiniz 8.420,10 "
    'TL. Bakiye 1.234,56 TL. Hesap 99887766';

void main() {
  test('the Ziraat code SMS shows merchant and amount only', () async {
    final notifications = FakeNotifications();
    expect(await handleBackgroundSms(args(ziraatOtp), notifications), isTrue);

    final shown = notifications.shown.single;
    expect(shown.title, 'Yeni banka harcaması');
    expect(shown.body, 'Kent Kart Isletme ₺105');
    final text = '${shown.title} ${shown.body}';
    for (final secret in ['482913', '77441199', 'sifre', 'Referans']) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
  });

  test('never the card, balance, limit or account numbers', () async {
    final notifications = FakeNotifications();
    await handleBackgroundSms(
      args(cardPurchase, sender: 'GARANTI BBVA'),
      notifications,
    );

    // It is a purchase, so a notification is shown...
    expect(notifications.shown.single.body, 'Migros Kadikoy ₺250,75');
    // ...without any of the other numbers in the message.
    final text = notifications.shown
        .map((n) => '${n.title} ${n.body}')
        .join(' ');
    for (final secret in [
      '4543',
      '1234',
      '8.420',
      '1.234,56',
      '99887766',
      'limit',
      'Bakiye',
    ]) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
  });

  test('bankNotificationText uses only the parsed fields', () {
    final parsed = parseBankSms(ziraatOtp, sender: 'ZIRAAT') as BankPurchase;
    final text = bankNotificationText(parsed);
    expect(
      (text.title, text.body),
      ('Yeni banka harcaması', 'Kent Kart Isletme ₺105'),
    );
  });

  test('in English: English text, the amount still read as Turkish', () {
    appLanguage = AppLanguage.en;
    addTearDown(() => appLanguage = AppLanguage.tr);
    final parsed = parseBankSms(ziraatOtp, sender: 'ZIRAAT') as BankPurchase;
    final text = bankNotificationText(parsed);
    expect(
      (text.title, text.body),
      ('New bank expense', 'Kent Kart Isletme ₺105'),
    );
  });

  test('an incoming havale shows nothing', () async {
    final notifications = FakeNotifications();
    expect(
      await handleBackgroundSms(args(ziraatHavale), notifications),
      isFalse,
    );
    expect(notifications.shown, isEmpty);
  });

  test('a login code or a non-bank SMS shows nothing', () async {
    final notifications = FakeNotifications();
    for (final body in [
      'Internet subesi giris sifreniz: 553311. Kimseyle paylasmayin.',
      'Kargonuz yola cikti.',
      '',
    ]) {
      expect(await handleBackgroundSms(args(body), notifications), isFalse);
    }
    expect(await handleBackgroundSms(const [], notifications), isFalse);
    expect(notifications.shown, isEmpty);
  });

  test('the same SMS twice replaces its notification', () async {
    final notifications = FakeNotifications();
    await handleBackgroundSms(args(ziraatOtp), notifications);
    await handleBackgroundSms(args(ziraatOtp), notifications);
    expect(notifications.shown, hasLength(1));
  });
}
