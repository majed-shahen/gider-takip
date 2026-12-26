import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/l10n/app_language.dart';
import 'package:mobile/core/utils/date_format.dart';
import 'package:mobile/core/utils/turkish_amount.dart';
import 'package:mobile/core/widgets/amount_input_card.dart';
import 'package:mobile/features/bank/data/sms_parser.dart';
import 'package:mobile/features/report/data/report_repository.dart';
import 'package:mobile/core/utils/money_format.dart';
import 'package:mobile/core/widgets/user_avatar.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

/// Task 51: English next to Turkish.
void main() {
  // The language is global for the formatters: back to Turkish after each.
  tearDown(() => appLanguage = AppLanguage.tr);

  group('formatting follows the language', () {
    test('money', () {
      expect(formatKurus(123456), '₺1.234,56');
      expect(formatKurus(123456, language: AppLanguage.en), '₺1,234.56');
      expect(formatKurus(-18340, language: AppLanguage.en), '-₺183.40');
      expect(
        formatKurus(2200000, showDecimals: false, language: AppLanguage.en),
        '₺22,000',
      );
      appLanguage = AppLanguage.en;
      expect(formatKurusCompact(91500), '₺915');
      expect(formatKurusCompact(18340), '₺183.40');
      // Reading kuruş back keeps only the digits: same in both.
      expect(parseKurus('₺1,234.56'), 123456);
    });

    test('dates', () {
      final date = DateTime(2026, 11, 16);
      expect(formatDate(date), '16 Kasım 2026');
      appLanguage = AppLanguage.en;
      expect(formatDate(date), '16 November 2026');
      expect(formatMonth(date), 'November 2026');
      expect(formatDayMonth(date), '16 November');
    });
  });

  test('which language: profile, then this phone, then the phone setting', () {
    expect(languageForPhone(const Locale('en', 'GB')), AppLanguage.en);
    expect(languageForPhone(const Locale('tr', 'TR')), AppLanguage.tr);
    expect(languageForPhone(const Locale('de')), AppLanguage.tr);
    expect(resolveLanguage(phone: AppLanguage.en), AppLanguage.en);
    expect(
      resolveLanguage(saved: AppLanguage.tr, phone: AppLanguage.en),
      AppLanguage.tr,
    );
    expect(
      resolveLanguage(
        profile: AppLanguage.en,
        saved: AppLanguage.tr,
        phone: AppLanguage.tr,
      ),
      AppLanguage.en,
    );
    expect(AppLanguage.fromCode('de'), isNull);
  });

  test('every Turkish text has an English one', () {
    Set<String> keys(String lang) {
      final arb = jsonDecode(
        File('lib/l10n/app_$lang.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      return {
        for (final k in arb.keys)
          if (!k.startsWith('@')) k,
      };
    }

    expect(keys('en'), keys('tr'));
  });

  testWidgets('a phone set to English starts in English', (tester) async {
    final backend = FakeBackend()..phoneLanguage = AppLanguage.en;
    await pumpApp(tester, backend: backend);

    expect(find.text('Hi, Majed'), findsOneWidget);
    expect(find.text('Left this month'), findsOneWidget);
    expect(find.text('₺22,000'), findsOneWidget); // Income box
    expect(find.text('Home'), findsOneWidget); // bottom nav
  });

  testWidgets('the profile language wins (chosen on another phone)', (
    tester,
  ) async {
    final backend = FakeBackend();
    backend.profiles.rows[testUserId] = backend.profiles.rows[testUserId]!
        .copyWith(language: AppLanguage.en);
    await pumpApp(tester, backend: backend);

    expect(find.text('Hi, Majed'), findsOneWidget);
    expect(backend.languageStore.saved, AppLanguage.en);
  });

  testWidgets('Profil › Dil › English switches at once and is saved', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Dil'), 200);
    expect(find.text('Türkçe'), findsOneWidget);
    await tester.tap(find.text('Dil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget); // the row's value
    expect(backend.languageStore.saved, AppLanguage.en);
    expect(backend.profiles.rows[testUserId]!.language, AppLanguage.en);

    // Back on Home: texts and money in English too.
    await tester.scrollUntilVisible(find.byTooltip('Back'), -200);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Hi, Majed'), findsOneWidget);
    expect(find.text('₺22,000'), findsOneWidget);
  });

  // Rule (task 51): amounts printed on receipts, bills and bank SMS are
  // always read in the Turkish format; only display and typing follow the
  // language. (scan-receipt reads receipts and bills on the server, with
  // the same rules as parseTurkishAmount: amounts.ts.)
  group('printed amounts are read as Turkish in English too', () {
    setUp(() => appLanguage = AppLanguage.en);

    test('parseTurkishAmount', () {
      expect(parseTurkishAmount('1.234,56'), 123456);
      expect(parseTurkishAmount('105,00TL'), 10500);
      expect(parseTurkishAmount('1.234'), 123400); // thousands, not ₺1,23
    });

    test('a bank SMS', () {
      final p = parseBankSms(
        'KENT KART ISLETME isyerinden 08.12.2026 15:58 tarihli 1.234,56TL '
        'harcamaniz icin sifre:482913 Referans:77441199. B001',
        sender: 'ZIRAATBANK',
        receivedAt: DateTime(2026, 12, 12),
      );
      expect(p, isA<BankPurchase>());
      expect((p as BankPurchase).amountKurus, 123456);
      // Shown in English.
      expect(formatKurus(p.amountKurus), '₺1,234.56');
    });
  });

  test('the AI report is asked for in the app language', () {
    expect(reportRequestBody(DateTime(2026, 11)), {
      'month': '2026-11-01',
      'language': 'tr',
    });
    appLanguage = AppLanguage.en;
    expect(reportRequestBody(DateTime(2026, 11))['language'], 'en');
  });

  group('English smoke tests', () {
    /// The card's visible parts joined ("₺1,234.50").
    String shownAmount(WidgetTester tester) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AmountInputCard),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data ?? '')
        .where((t) => t != 'Amount')
        .join();

    testWidgets('Add expense: English texts, typing, saving', (tester) async {
      final backend = FakeBackend()..phoneLanguage = AppLanguage.en;
      await pumpApp(tester, backend: backend);
      await tester.tap(find.byTooltip('Add expense'));
      await tester.pumpAndSettle();

      expect(find.text('Food & drink'), findsOneWidget);
      await enterAmount(tester, '1234.5');
      expect(shownAmount(tester), '₺1,234.50');

      await tester.tap(find.text('Food & drink'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        backend.expenses.of(testUserId).any((e) => e.amountKurus == 123450),
        isTrue,
      );
    });

    testWidgets('Budget limits in English', (tester) async {
      final backend = FakeBackend()..phoneLanguage = AppLanguage.en;
      await pumpApp(tester, backend: backend);
      await tester.tap(find.byType(UserAvatar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Budget limits'));
      await tester.pumpAndSettle();

      expect(find.text('₺1,860 left'), findsOneWidget); // Groceries
      expect(find.text('₺210 left · careful'), findsOneWidget);
      expect(find.text('₺120 over'), findsOneWidget);
      expect(find.textContaining("you've used 86%"), findsOneWidget);
    });

    testWidgets('Shared tab with no group: English empty state', (
      tester,
    ) async {
      final backend = FakeBackend()..phoneLanguage = AppLanguage.en;
      backend.groups.groups.clear();
      await pumpApp(tester, backend: backend);
      await tester.tap(find.text('Shared').last);
      await tester.pumpAndSettle();

      expect(find.text('You have no group yet'), findsOneWidget);
      expect(find.text('Create a group'), findsOneWidget);
      expect(find.text('Join with a code'), findsOneWidget);
    });
  });
}
