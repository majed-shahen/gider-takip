import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/groups/data/equal_split.dart';

void main() {
  group('equalSplit (like add_group_expense, 0003)', () {
    test('leftover kuruş go to the payer', () {
      expect(equalSplit(10000, 3), (each: 3333, payer: 3334));
      expect(equalSplit(64000, 3), (each: 21333, payer: 21334));
    });

    test('an even amount splits evenly', () {
      expect(equalSplit(30000, 2), (each: 15000, payer: 15000));
    });

    test('the shares always add up to the amount', () {
      for (final (amount, count) in [(1, 4), (99999, 7), (5, 5), (640, 1)]) {
        final s = equalSplit(amount, count);
        expect(s.payer + s.each * (count - 1), amount);
      }
    });

    test('a group alone: the payer pays all', () {
      expect(equalSplit(640, 1), (each: 640, payer: 640));
    });
  });
}
