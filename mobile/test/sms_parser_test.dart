import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bank/data/bank_duplicates.dart';
import 'package:mobile/features/bank/data/bank_transaction.dart';
import 'package:mobile/features/bank/data/merchant_categories.dart';
import 'package:mobile/features/bank/data/sms_parser.dart';

/// The user's real Ziraat messages; the secret parts are made-up digits so
/// the tests can prove they never reach the result.
const ziraatOtp =
    'KENT KART ISLETME isyerinden 08.12.2026 15:58 tarihli 105,00TL '
    'harcamaniz icin sifre:482913 Referans:77441199.Lutfen sifreyi '
    'kimseyle paylasmayin B001';
const ziraatHavale =
    "Sayin MAJED SHAHEN, 12.12.2026 tarihinde, saat 18:57'de MAJED SHAHEN "
    'tarafindan, 12345678 nolu hesabiniza 570,00 TL havale aktarilmistir. B001';

BankPurchase purchase(SmsParse p) {
  expect(p, isA<BankPurchase>());
  return p as BankPurchase;
}

void main() {
  final received = DateTime(2026, 12, 12, 10);

  group('Ziraat (verified)', () {
    test('online-payment code SMS → a purchase candidate', () {
      final p = purchase(
        parseBankSms(ziraatOtp, sender: 'ZIRAATBANK', receivedAt: received),
      );
      expect(p.bank, 'Ziraat Bankası');
      expect(p.merchant, 'KENT KART ISLETME');
      expect(p.amountKurus, 10500);
      expect(p.occurredAt, DateTime(2026, 12, 8, 15, 58));
      expect(p.kind, BankTxKind.onlineOtp);
      expect(p.verified, isTrue);
    });

    test('pasted (no sender): still Ziraat, from the pattern', () {
      expect(purchase(parseBankSms(ziraatOtp)).bank, 'Ziraat Bankası');
    });

    test('the şifre and the reference never reach the result', () {
      final p = purchase(parseBankSms(ziraatOtp, sender: 'ZIRAATBANK'));
      final everything = [
        p.bank,
        p.merchant,
        '${p.amountKurus}',
        '${p.occurredAt}',
        p.kind.dbValue,
        p.fingerprint,
        p.toString(),
      ].join(' ');
      for (final secret in ['482913', '77441199', 'sifre', 'Referans']) {
        expect(everything.contains(secret), isFalse, reason: secret);
      }
    });

    test('incoming havale → ignored, no name or account number kept', () {
      final p = parseBankSms(ziraatHavale, sender: 'ZIRAATBANK');
      expect(p, isA<IgnoredSms>());
      expect((p as IgnoredSms).reason, IgnoreReason.incoming);
      expect(p.toString().contains('MAJED'), isFalse);
    });
  });

  group('general rules (unverified)', () {
    test('"kartınızla … MERCHANT\'ten … TL harcama"', () {
      final p = purchase(
        parseBankSms(
          "**** 4417 kartınızla ŞOK MARKET'ten 380,05 TL harcama yapılmıştır.",
          sender: 'GARANTI BBVA',
          receivedAt: received,
        ),
      );
      expect(p.merchant, 'ŞOK MARKET');
      expect(p.amountKurus, 38005);
      expect(p.bank, 'Garanti BBVA');
      expect(p.kind, BankTxKind.purchase);
      expect(p.occurredAt, received);
      expect(p.verified, isFalse);
      // The card digits are not in the merchant.
      expect(p.toString().contains('4417'), isFalse);
    });

    test('"… TL tutarındaki harcamanız MERCHANT işyerinde"', () {
      final p = purchase(
        parseBankSms(
          '1.250,90 TL tutarındaki harcamanız MIGROS KADIKOY üye işyerinde '
          '11.12.2026 12:30 tarihinde gerçekleşmiştir.',
          sender: 'AKBANK',
        ),
      );
      expect(p.merchant, 'MIGROS KADIKOY');
      expect(p.amountKurus, 125090);
      expect(p.occurredAt, DateTime(2026, 12, 11, 12, 30));
      expect(p.bank, 'Akbank');
    });

    test('"MERCHANT işyerinden … TL ödeme için doğrulama kodu" → online', () {
      final p = purchase(
        parseBankSms(
          'YEMEKSEPETI isyerinden 99,90 TL odeme icin dogrulama kodunuz: 112233',
          sender: 'ISBANK',
        ),
      );
      expect(p.merchant, 'YEMEKSEPETI');
      expect(p.amountKurus, 9990);
      expect(p.kind, BankTxKind.onlineOtp);
      expect(p.bank, 'İş Bankası');
      expect(p.toString().contains('112233'), isFalse);
    });
  });

  group('ignored', () {
    for (final (text, reason) in [
      ('Hesabinizdan 500,00 TL EFT gonderilmistir.', IgnoreReason.transfer),
      ('FAST ile 200 TL gonderildi. Ref: 99887766', IgnoreReason.transfer),
      ('Hesabiniza 1.000,00 TL yatirilmistir.', IgnoreReason.incoming),
      ('Guncel bakiyeniz 2.340,15 TL.', IgnoreReason.balance),
      ('Kampanya! 500 TL harcamaya 50 TL puan.', IgnoreReason.campaign),
      ('Internet subesi giris sifreniz: 445566', IgnoreReason.codeOnly),
      ('Yarin saat 3te gorusuruz', IgnoreReason.notBank),
    ]) {
      test('$reason: "$text"', () {
        final p = parseBankSms(text);
        expect(p, isA<IgnoredSms>());
        expect((p as IgnoredSms).reason, reason);
      });
    }
  });

  test('merchant cleaning: card masks and long numbers go', () {
    expect(cleanMerchant('**** 4417 ŞOK MARKET'), 'ŞOK MARKET');
    expect(cleanMerchant('MARKET 5412345678901234'), 'MARKET');
    expect(cleanMerchant('12345678'), isNull);
    expect(cleanMerchant("  'A101 -"), 'A101');
  });

  test('the same SMS twice has the same fingerprint', () {
    final a = purchase(parseBankSms(ziraatOtp, sender: 'ZIRAATBANK'));
    final b = purchase(parseBankSms(ziraatOtp));
    expect(a.fingerprint, b.fingerprint);
    expect(
      a.fingerprint,
      'ziraat bankasi|online_otp|KENT KART ISLETME|10500|2026-12-08T15:58',
    );
  });

  group('fingerprint of an SMS without a date (Ö1)', () {
    const noDate =
        "**** 4417 kartınızla ŞOK MARKET'ten 380,05 TL harcama yapılmıştır.";
    BankPurchase at(DateTime t) =>
        purchase(parseBankSms(noDate, sender: 'GARANTI BBVA', receivedAt: t));

    test('uses the day, so the inbox, live and paste times agree', () {
      final inbox = at(DateTime(2026, 12, 8, 15, 58, 59));
      final live = at(DateTime(2026, 12, 8, 15, 59, 1));
      final pasted = at(DateTime(2026, 12, 8, 21, 40));
      expect(inbox.timeFromText, isFalse);
      expect(live.fingerprint, inbox.fingerprint);
      expect(pasted.fingerprint, inbox.fingerprint);
      expect(inbox.fingerprint, 'purchase|ŞOK MARKET|38005|2026-12-08');
      // Pasted: no sender, so the bank is unknown; still the same key.
      final noSender = purchase(
        parseBankSms(noDate, receivedAt: DateTime(2026, 12, 8, 22)),
      );
      expect(noSender.bank, isNot(inbox.bank));
      expect(noSender.fingerprint, inbox.fingerprint);
      // The time is still shown.
      expect(inbox.occurredAt, DateTime(2026, 12, 8, 15, 58, 59));
    });

    test('another day is another purchase', () {
      expect(
        at(DateTime(2026, 12, 9, 0, 1)).fingerprint,
        isNot(at(DateTime(2026, 12, 8, 23, 59)).fingerprint),
      );
    });

    test('a date in the text keeps the minute', () {
      final p = purchase(parseBankSms(ziraatOtp, receivedAt: received));
      expect(p.timeFromText, isTrue);
      expect(p.fingerprint.endsWith('2026-12-08T15:58'), isTrue);
    });
  });

  test('cleanMerchant strips Turkish bank greeting prefixes', () {
    expect(cleanMerchant('Sayın Müşterimiz, MIGROS'), 'MIGROS');
    expect(cleanMerchant('Sayin Musterimiz MIGROS KADIKOY'), 'MIGROS KADIKOY');
    expect(cleanMerchant('Değerli Müşterimiz - ŞOK Market'), 'ŞOK MARKET');
    expect(cleanMerchant('Sayın Ahmet Yılmaz, BİM'), 'BİM');
    expect(cleanMerchant('Sayın Müşterimiz'), isNull);
  });

  test('merchant titles: ASCII capitals read as plain letters', () {
    expect(merchantTitle('KENT KART ISLETME'), 'Kent Kart Isletme');
    expect(merchantTitle('MIGROS KADIKOY'), 'Migros Kadikoy');
    expect(merchantTitle('ŞOK MARKET'), 'Şok Market');
    expect(merchantTitle('IŞIK KIRTASİYE'), 'Işık Kırtasiye');
  });

  test('suggested category', () {
    expect(suggestCategory('KENT KART ISLETME'), ExpenseCategory.ulasim);
    expect(suggestCategory('ŞOK MARKET'), ExpenseCategory.market);
    expect(suggestCategory('BİM'), ExpenseCategory.market);
    expect(suggestCategory('BİMEKS'), ExpenseCategory.diger);
    expect(suggestCategory('STARBUCKS KADIKOY'), ExpenseCategory.yemeIcme);
    expect(suggestCategory('NETFLIX.COM'), ExpenseCategory.eglence);
    expect(suggestCategory('TURKCELL'), ExpenseCategory.fatura);
    expect(suggestCategory('ECZANE DENIZ'), ExpenseCategory.kisiselBakim);
    expect(suggestCategory('XYZ LTD'), ExpenseCategory.diger);
  });

  group('duplicate expense', () {
    Expense expense(int kurus, DateTime date) => Expense(
      id: 'e$kurus${date.day}',
      title: 'Kent Kart',
      amountKurus: kurus,
      category: ExpenseCategory.ulasim,
      date: date,
      owner: ExpenseOwner.me,
      source: ExpenseSource.manual,
    );

    test('same amount on the same day → warning', () {
      final match = findBankDuplicate(
        amountKurus: 10500,
        occurredAt: DateTime(2026, 12, 8, 15, 58),
        expenses: [
          expense(10500, DateTime(2026, 12, 7)),
          expense(10500, DateTime(2026, 12, 8, 9)),
        ],
      );
      expect(match?.date, DateTime(2026, 12, 8, 9));
    });

    test('another day or amount → none', () {
      expect(
        findBankDuplicate(
          amountKurus: 10500,
          occurredAt: DateTime(2026, 12, 8),
          expenses: [
            expense(10500, DateTime(2026, 12, 9)),
            expense(10600, DateTime(2026, 12, 8)),
          ],
        ),
        isNull,
      );
    });
  });
}
