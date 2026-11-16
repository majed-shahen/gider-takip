import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/money_format.dart';

void main() {
  test('formats Turkish lira', () {
    expect(formatTry(8320), '₺8.320,00');
    expect(formatTry(22000, decimals: 0), '₺22.000');
    expect(formatTry(-183.4), '-₺183,40');
    expect(formatTry(95), '₺95,00');
    expect(formatTry(1234567.5), '₺1.234.567,50');
    expect(formatTry(0), '₺0,00');
  });
}
