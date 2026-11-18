import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/money_format.dart';

void main() {
  test('formatKurus formats Turkish lira', () {
    expect(formatKurus(832000), '₺8.320,00');
    expect(formatKurus(2200000, showDecimals: false), '₺22.000');
    expect(formatKurus(-18340), '-₺183,40');
    expect(formatKurus(9500), '₺95,00');
    expect(formatKurus(5), '₺0,05');
    expect(formatKurus(123456750), '₺1.234.567,50');
    expect(formatKurus(0), '₺0,00');
  });

  test('parseKurus keeps only digits', () {
    expect(parseKurus('₺183,40'), 18340);
    expect(parseKurus('₺1.234,00'), 123400);
    expect(parseKurus(''), 0);
  });

  // Amount entry rules: test/amount_entry_test.dart.
}
