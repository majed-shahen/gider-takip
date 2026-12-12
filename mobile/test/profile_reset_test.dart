import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/widgets/user_avatar.dart';
import 'package:mobile/features/profile/data/data_reset_repository.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

const _personalButton = 'Harcamalarımı sıfırla';
const _everythingButton = 'Her şeyi sıfırla';
const _confirmLabel = 'Onaylamak için SIFIRLA yaz';
const _sharedPhoto = '$testUserId/receipt-shared.jpg';
const _soloPhoto = '$testUserId/receipt-solo.jpg';

/// Two saved receipts: one only mine, one with an Ortak item in Kuzeykent
/// Evi (Ekmek ₺30 Ben + Deterjan ₺60 Ortak, ₺6 discount), plus a scan in
/// the daily log.
Future<FakeBackend> _backendWithReceipts() async {
  final backend = FakeBackend();
  await backend.receipts.save(
    receiptId: 'receipt-solo',
    imagePath: _soloPhoto,
    receipt: ScannedReceipt(
      status: ScanStatus.ok,
      merchant: 'Test Bakkal',
      purchasedAt: DateTime.now(),
      totalKurus: 2000,
      items: const [
        ScannedItem(
          name: 'Süt',
          totalKurus: 2000,
          category: ExpenseCategory.market,
        ),
      ],
    ),
  );
  await backend.receipts.save(
    receiptId: 'receipt-shared',
    imagePath: _sharedPhoto,
    groupId: 'group-kuzeykent',
    receipt: ScannedReceipt(
      status: ScanStatus.ok,
      merchant: 'Test Market',
      purchasedAt: DateTime.now(),
      totalKurus: 8400,
      discountKurus: 600,
      items: const [
        ScannedItem(
          name: 'Ekmek',
          totalKurus: 3000,
          category: ExpenseCategory.market,
        ),
        ScannedItem(
          name: 'Deterjan',
          totalKurus: 6000,
          category: ExpenseCategory.temizlik,
          shared: true,
        ),
      ],
    ),
  );
  backend.receipts.photos.addAll([_soloPhoto, _sharedPhoto]);
  backend.receipts.scanned.add(_soloPhoto);
  return backend;
}

/// Every balance of mine at ₺0, so "Her şeyi sıfırla" may run.
void _settleAll(FakeBackend backend) {
  for (final g in backend.groups.groups) {
    g.nets.updateAll((_, _) => 0);
  }
}

/// Home → avatar → Profil.
Future<void> _openProfile(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend);
  await tester.tap(find.byType(UserAvatar));
  await tester.pumpAndSettle();
}

/// Scrolls Profil (its list builds lazily) until [text] shows, and taps it.
Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Back to the top of Profil (the header with the name and Geri).
Future<void> _scrollToTop(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
  await tester.pumpAndSettle();
}

Finder _sheetButton() => find.widgetWithText(FilledButton, _everythingButton);

bool _enabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_sheetButton()).onPressed != null;

void main() {
  group('"Harcamalarımı sıfırla"', () {
    testWidgets('deletes my personal data; groups and the account stay', (
      tester,
    ) async {
      final backend = await _backendWithReceipts();
      final groupExpenses = backend.expenses.groupRows.length;
      final groupBills = backend.bills.groupBills.length;
      await _openProfile(tester, backend);

      await _tapText(tester, _personalButton);
      expect(find.text('Emin misin?'), findsOneWidget);
      expect(find.textContaining('Kalacak: hesabın, adın'), findsOneWidget);
      await tester.tap(find.text('Sıfırla'));
      await tester.pumpAndSettle();

      expect(find.text('Verilerin sıfırlandı.'), findsOneWidget);
      // Profil loaded again: no income, no limits; the name stays.
      await _scrollToTop(tester);
      expect(find.text('₺22.000'), findsNothing);
      expect(find.text('4 kategori'), findsNothing);
      expect(find.text('Majed'), findsOneWidget);

      expect(backend.expenses.of(testUserId), isEmpty);
      expect(backend.budget.of(testUserId), isEmpty);
      expect(
        backend.bills.billsOf(testUserId).where((b) => b.groupId == null),
        isEmpty,
      );
      expect(
        backend.bills.recurringOf(testUserId).where((r) => r.groupId == null),
        isEmpty,
      );
      expect(backend.profiles.rows[testUserId]!.monthlyIncomeKurus, 0);
      expect(backend.profiles.rows[testUserId]!.displayName, 'Majed');

      // Group data is untouched.
      expect(backend.expenses.groupRows, hasLength(groupExpenses));
      expect(backend.bills.groupBills, hasLength(groupBills));
      expect(
        backend.groups.groups.where((g) => g.hasCurrent(testUserId)),
        hasLength(2),
      );

      // The receipt only mine is gone with its photo; the shared one keeps
      // its Ortak side (₺56 = the group expense) and its photo.
      expect(backend.receipts.saved.keys, ['receipt-shared']);
      expect(backend.receipts.photos, {_sharedPhoto});
      final shared = backend.receipts.saved['receipt-shared']!.receipt;
      expect(shared.items.map((i) => i.name), ['Deterjan']);
      expect(shared.totalKurus, 5600);
      expect(shared.discountKurus, 400);

      // The daily scan log is kept.
      expect(backend.receipts.scanned, [_soloPhoto]);
    });

    testWidgets('Home shows the empty state afterwards', (tester) async {
      final backend = FakeBackend();
      await _openProfile(tester, backend);

      await _tapText(tester, _personalButton);
      await tester.tap(find.text('Sıfırla'));
      await tester.pumpAndSettle();
      await _scrollToTop(tester);
      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();

      expect(find.text('Henüz harcama yok'), findsOneWidget);
    });

    testWidgets('Vazgeç changes nothing', (tester) async {
      final backend = FakeBackend();
      final before = backend.expenses.of(testUserId).length;
      await _openProfile(tester, backend);

      await _tapText(tester, _personalButton);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(backend.reset.personalResets, 0);
      expect(backend.expenses.of(testUserId), hasLength(before));
      await _scrollToTop(tester);
      expect(find.text('₺22.000'), findsOneWidget);
    });
  });

  group('"Her şeyi sıfırla"', () {
    testWidgets('a balance that isn\'t 0 blocks it: no sheet, no change', (
      tester,
    ) async {
      final backend = FakeBackend();
      final before = backend.expenses.of(testUserId).length;
      await _openProfile(tester, backend);

      await _tapText(tester, _everythingButton);

      // Both sample groups have a balance; the first by name is named.
      expect(find.text('Önce Kuzeykent Evi grubunda hesaplaş'), findsOneWidget);
      expect(find.text(_confirmLabel), findsNothing);
      expect(backend.reset.everythingResets, 0);
      expect(backend.expenses.of(testUserId), hasLength(before));
    });

    testWidgets('the button works only after typing SIFIRLA; then I leave '
        'every group', (tester) async {
      final backend = await _backendWithReceipts();
      _settleAll(backend);
      await _openProfile(tester, backend);

      await _tapText(tester, _everythingButton);
      expect(find.text(_confirmLabel), findsOneWidget);
      expect(_enabled(tester), isFalse);

      final field = find.byType(TextField);
      for (final wrong in ['sıfırla', 'SIFIRL', 'RESET']) {
        await tester.enterText(field, wrong);
        await tester.pump();
        expect(_enabled(tester), isFalse, reason: wrong);
      }
      await tester.enterText(field, 'SIFIRLA');
      await tester.pump();
      expect(_enabled(tester), isTrue);

      await tester.tap(_sheetButton());
      await tester.pumpAndSettle();

      expect(find.text(_confirmLabel), findsNothing);
      expect(find.text('Verilerin sıfırlandı.'), findsOneWidget);
      expect(backend.reset.everythingResets, 1);
      expect(
        backend.groups.groups.where((g) => g.hasCurrent(testUserId)),
        isEmpty,
      );
      // Kuzeykent Evi had an owner (me): it passes to Ahmet.
      final kuzeykent = backend.groups.groups.firstWhere(
        (g) => g.id == 'group-kuzeykent',
      );
      expect(
        kuzeykent.members.singleWhere((m) => m.isOwner).userId,
        'user-ahmet',
      );
      // The personal part is reset too; the shared expense stays.
      expect(backend.expenses.of(testUserId), isEmpty);
      expect(backend.profiles.rows[testUserId]!.monthlyIncomeKurus, 0);
      expect(backend.receipts.saved.keys, ['receipt-shared']);
      expect(backend.receipts.scanned, [_soloPhoto]);
    });

    testWidgets('refused by the server: the message shows, nothing changes', (
      tester,
    ) async {
      final backend = FakeBackend();
      _settleAll(backend);
      final before = backend.expenses.of(testUserId).length;
      backend.reset.failNext = const SettleBeforeReset('Yurt · Oda 204');
      await _openProfile(tester, backend);

      await _tapText(tester, _everythingButton);
      await tester.enterText(find.byType(TextField), 'SIFIRLA');
      await tester.pump();
      await tester.tap(_sheetButton());
      await tester.pumpAndSettle();

      expect(
        find.text('Önce Yurt · Oda 204 grubunda hesaplaş'),
        findsOneWidget,
      );
      // The sheet stays open; nothing was reset.
      expect(find.text(_confirmLabel), findsOneWidget);
      expect(backend.reset.everythingResets, 0);
      expect(backend.expenses.of(testUserId), hasLength(before));
      expect(
        backend.groups.groups.where((g) => g.hasCurrent(testUserId)),
        hasLength(2),
      );
    });
  });

  group('resetErrorFrom', () {
    test('settle_before_reset names the group from the detail', () {
      final error = resetErrorFrom(
        const PostgrestException(
          message: 'settle_before_reset',
          details: 'Kuzeykent Evi',
        ),
      );
      expect(error, isA<SettleBeforeReset>());
      expect(error.toString(), 'Önce Kuzeykent Evi grubunda hesaplaş');
    });

    test('any other error stays as it is', () {
      const other = PostgrestException(message: 'boom');
      expect(resetErrorFrom(other), same(other));
    });
  });
}
