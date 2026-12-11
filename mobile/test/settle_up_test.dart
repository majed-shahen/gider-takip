import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/groups/data/settle_up.dart';

Transfer _t(String from, String to, int amount) =>
    Transfer(fromUserId: from, toUserId: to, amountKurus: amount);

/// Applies [transfers] to [nets]: every balance must end at 0.
Map<String, int> _after(Map<String, int> nets, List<Transfer> transfers) {
  final result = Map.of(nets);
  for (final t in transfers) {
    result[t.fromUserId] = result[t.fromUserId]! + t.amountKurus;
    result[t.toUserId] = result[t.toUserId]! - t.amountKurus;
  }
  return result;
}

void main() {
  test('the mockup: Ahmet → Majed ₺275, Yusuf → Majed ₺140', () {
    expect(simplifyDebts({'majed': 41500, 'ahmet': -27500, 'yusuf': -14000}), [
      _t('ahmet', 'majed', 27500),
      _t('yusuf', 'majed', 14000),
    ]);
  });

  test('two creditors, two debtors: at most n − 1 payments, all settled', () {
    final nets = {'a': 30000, 'b': 10000, 'c': -25000, 'd': -15000};
    final transfers = simplifyDebts(nets);
    expect(transfers.length, lessThanOrEqualTo(3));
    expect(_after(nets, transfers).values, everyElement(0));
    // Largest debtor pays largest creditor first.
    expect(transfers.first, _t('c', 'a', 25000));
  });

  test('odd kuruş amounts stay exact', () {
    final nets = {'a': 6667, 'b': -3333, 'c': -3334};
    final transfers = simplifyDebts(nets);
    expect(_after(nets, transfers).values, everyElement(0));
    expect(transfers.fold(0, (s, t) => s + t.amountKurus), 6667);
  });

  test('everyone at 0, or no one: no payments', () {
    expect(simplifyDebts({'a': 0, 'b': 0}), isEmpty);
    expect(simplifyDebts({}), isEmpty);
  });

  test('a member who left still pays or gets paid', () {
    // "left" owes; the group can still see and settle it.
    final nets = {'me': 20000, 'left': -20000, 'other': 0};
    expect(simplifyDebts(nets), [_t('left', 'me', 20000)]);
  });

  test('ties are broken by user id, so the order is always the same', () {
    final a = simplifyDebts({'x': 100, 'y': 100, 'p': -100, 'q': -100});
    final b = simplifyDebts({'q': -100, 'p': -100, 'y': 100, 'x': 100});
    expect(a, b);
    expect(a.first, _t('p', 'x', 100));
  });

  test('nets that do not add up to 0: the leftover is not invented', () {
    final transfers = simplifyDebts({'a': 500, 'b': -300});
    expect(transfers, [_t('b', 'a', 300)]);
  });
}
