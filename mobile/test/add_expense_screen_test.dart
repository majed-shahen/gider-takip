import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/amount_input_card.dart';

import 'helpers/amount_input.dart';
import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// Starts the app on a phone-sized screen and opens Gider Ekle via "+".
  Future<void> openAddExpense(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
      .enabled;

  /// The amount as the card shows it: its visible parts joined ("₺250,00").
  String shownAmount(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(AmountInputCard),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? '')
      .where((t) => t != 'Tutar')
      .join();

  testWidgets('Kaydet needs an amount above 0 and a category', (tester) async {
    await openAddExpense(tester);
    expect(find.text('Gider ekle'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);

    // Amount only.
    await enterAmount(tester, '250');
    expect(shownAmount(tester), '₺250,00');
    expect(saveEnabled(tester), isFalse);

    // Amount + category.
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isTrue);

    // Amount back to 0 (3 backspaces).
    await enterAmount(tester, '', backspaces: 3);
    expect(shownAmount(tester), '₺0,00');
    expect(saveEnabled(tester), isFalse);

    // Category only (tapping the selected chip again clears it).
    await enterAmount(tester, '5');
    await tester.tap(find.text('Market'));
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('saving adds the expense to Home', (tester) async {
    await openAddExpense(tester);

    await enterAmount(tester, '250');
    await tester.tap(find.text('Yeme İçme'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    // Back on Home: the new expense is the newest row.
    expect(find.text('Son harcamalar'), findsOneWidget);
    expect(find.text('Yeme İçme'), findsOneWidget);
    expect(find.text('Yeme İçme · Elle eklendi'), findsOneWidget);
    expect(find.text('-₺250,00'), findsOneWidget);

    // Balance card: ₺22.000 − ₺13.680 − ₺250 = ₺8.070,00.
    expect(find.text('₺8.070,00'), findsOneWidget);
    expect(find.text('₺13.930'), findsOneWidget);

    // Still only 3 rows: the oldest of them dropped off.
    expect(find.text('Elektrik faturası'), findsNothing);
  });

  group('Ortak ev', () {
    /// Taps [finder] after scrolling it onto the screen.
    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('two groups: pick one, see the split, Home counts my share', (
      tester,
    ) async {
      final backend = await pumpApp(tester);
      await tester.tap(find.byTooltip('Gider ekle'));
      await tester.pumpAndSettle();

      await enterAmount(tester, '640');
      await tester.tap(find.text('Market'));
      await tester.pump();
      await tapVisible(tester, find.text('Ortak Ev'));

      // In two groups: one must be picked before saving.
      expect(find.text('Hangi grup?'), findsOneWidget);
      expect(saveEnabled(tester), isFalse);
      await tapVisible(tester, find.text('Yurt · Oda 204'));
      expect(
        find.text('Yurt · Oda 204 · 2 kişi · kişi başı ₺320,00'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Kuzeykent Evi'));
      expect(
        find.text(
          'Kuzeykent Evi · 3 kişi · senin payın ₺213,34, diğerleri ₺213,33',
        ),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isTrue);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      final saved = backend.expenses.groupRows.single;
      expect(saved.expense.groupId, 'group-kuzeykent');
      expect(saved.shares[testUserId], 21334);

      // Home: the row shows my share and the total; the month counts my
      // share only: ₺22.000 − ₺13.680 − ₺213,34 = ₺8.106,66.
      expect(find.text('-₺213,34'), findsOneWidget);
      expect(find.text('Market · Ortak · toplam ₺640'), findsOneWidget);
      expect(find.text('₺8.106,66'), findsOneWidget);
    });

    testWidgets('one group: chosen by itself, no picker', (tester) async {
      final backend = FakeBackend();
      backend.groups.groups.removeAt(1); // only Kuzeykent Evi is left
      await pumpApp(tester, backend: backend);
      await tester.tap(find.byTooltip('Gider ekle'));
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('Ortak Ev'));
      expect(find.text('Hangi grup?'), findsNothing);
      expect(
        find.text('Kuzeykent Evi · 3 kişi · eşit bölünür'),
        findsOneWidget,
      );

      await enterAmount(tester, '300');
      await tester.tap(find.text('Market'));
      await tester.pump();
      expect(
        find.text('Kuzeykent Evi · 3 kişi · kişi başı ₺100,00'),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isTrue);
    });

    testWidgets('Kişiye özel: only the picked share; only me is blocked', (
      tester,
    ) async {
      final backend = FakeBackend();
      backend.groups.groups.removeAt(1); // only Kuzeykent Evi is left
      await pumpApp(tester, backend: backend);
      await tester.tap(find.byTooltip('Gider ekle'));
      await tester.pumpAndSettle();
      await enterAmount(tester, '300');
      await tester.tap(find.text('Market'));
      await tester.pump();
      await tapVisible(tester, find.text('Ortak Ev'));
      await tapVisible(tester, find.text('Kişiye özel'));

      // Only me: no group expense, "Sadece bana" offered.
      await tapVisible(tester, find.text('Majed (sen)'));
      expect(
        find.text('Sadece sen seçildin: bu senin giderin.'),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isFalse);

      await tapVisible(tester, find.text('Ahmet'));
      expect(
        find.text('Kuzeykent Evi · 2 kişi · senin payın ₺150,00'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Kaydet'));

      expect(backend.expenses.lastPeople, [testUserId, 'user-ahmet']);
      expect(backend.expenses.groupRows.single.shares, {
        testUserId: 15000,
        'user-ahmet': 15000,
        'user-yusuf': 0,
      });
    });

    testWidgets('"Ortak gider ekle" in a group opens the form for it', (
      tester,
    ) async {
      final backend = await pumpApp(tester);
      await tester.tap(find.text('Ortak Ev').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yurt · Oda 204'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Ortak gider ekle'));

      expect(find.text('Gider ekle'), findsOneWidget);
      await enterAmount(tester, '100');
      await tester.tap(find.text('Market'));
      await tester.pump();
      await tester.ensureVisible(find.text('Ortak Ev'));
      await tester.pumpAndSettle();
      expect(
        find.text('Yurt · Oda 204 · 2 kişi · kişi başı ₺50,00'),
        findsOneWidget,
      );

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(backend.expenses.groupRows.single.expense.groupId, 'group-yurt');
      // Back on the group, which reloaded: I paid ₺100, my share is ₺50,
      // so I owe Elif ₺120 − ₺50 = ₺70.
      expect(find.text('Ortak gider ekle'), findsOneWidget);
      expect(backend.groups.groups[1].nets[testUserId], -7000);
    });
  });

  group('large amount (Tutarı kontrol et)', () {
    testWidgets('over ₺20.000: Düzelt saves nothing, Kaydet saves', (
      tester,
    ) async {
      await openAddExpense(tester);
      await enterAmount(tester, '25000');
      await tester.tap(find.text('Market'));
      await tester.pump();

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Tutarı kontrol et'), findsOneWidget);
      expect(find.text('₺25.000,00 girdin. Doğru mu?'), findsOneWidget);

      await tester.tap(find.text('Düzelt'));
      await tester.pumpAndSettle();
      expect(find.text('Gider ekle'), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Son harcamalar'), findsOneWidget);
      expect(find.text('-₺25.000,00'), findsOneWidget);
    });

    testWidgets('exactly ₺20.000 saves without asking', (tester) async {
      await openAddExpense(tester);
      await enterAmount(tester, '20000');
      await tester.tap(find.text('Market'));
      await tester.pump();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Tutarı kontrol et'), findsNothing);
      expect(find.text('Son harcamalar'), findsOneWidget);
    });
  });
}
