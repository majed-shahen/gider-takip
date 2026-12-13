import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/groups/data/ledger.dart';

import 'helpers/sample_groups.dart';

void main() {
  const me = 'me';
  const ali = 'ali';

  LedgerLine line(
    String part, {
    String label = 'BİM',
    String? detail,
    LedgerKind kind = LedgerKind.expense,
  }) => LedgerLine(
    key: 'k',
    kind: kind,
    date: DateTime(2026, 12, 1),
    label: label,
    detail: detail,
    amountKurus: 100,
    creditorId: me,
    debtorId: ali,
    paid: false,
    part: part,
  );

  test('line titles: ortak with/without a name, item, payment, manual', () {
    expect(line('ortak', detail: 'akşam yemeği').title, 'BİM (akşam yemeği)');
    expect(line('ortak').title, 'BİM · ortak');
    final item = line('item-1', detail: 'Bisküvi');
    expect(item.title, 'Bisküvi');
    expect(item.subtitle, 'BİM');
    expect(line('all', label: 'Elektrik').title, 'Elektrik');
    expect(line('all', kind: LedgerKind.payment).title, 'Ödeme');
    expect(
      line('all', label: '', kind: LedgerKind.manual).title,
      'Elle eklenen satır',
    );
  });

  test('the balance is the sum of the unpaid lines, signed for me', () {
    final lines = [
      sampleLine('a', 'Migros', 27500, me, ali), // ali owes me
      sampleLine('b', 'Kira', 12000, ali, me), // I owe ali
      sampleLine('c', 'Su', 5000, me, ali).copyWith(paid: true),
    ];
    expect(pairBalance(lines, me), 15500);
    expect(pairBalance(lines, ali), -15500);
  });

  test('months: newest first, lines newest first inside', () {
    final months = ledgerMonths([
      sampleLine('a', 'A', 1, me, ali, date: DateTime(2026, 11, 3)),
      sampleLine('b', 'B', 1, me, ali, date: DateTime(2026, 12, 1)),
      sampleLine('c', 'C', 1, me, ali, date: DateTime(2026, 12, 9)),
    ]);
    expect(months.map((m) => m.month), [
      DateTime(2026, 12),
      DateTime(2026, 11),
    ]);
    expect(months.first.lines.map((l) => l.label), ['C', 'B']);
  });
}
