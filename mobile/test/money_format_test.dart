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

  test('KurusInputFormatter shifts digits in from the right', () {
    final formatter = KurusInputFormatter();
    var value = const TextEditingValue(text: '₺0,00');
    for (final digit in ['1', '8', '3', '4', '0']) {
      value = formatter.formatEditUpdate(
        value,
        TextEditingValue(text: value.text + digit),
      );
    }
    expect(value.text, '₺183,40');

    // Backspace removes the last digit.
    value = formatter.formatEditUpdate(
      value,
      TextEditingValue(text: value.text.substring(0, value.text.length - 1)),
    );
    expect(value.text, '₺18,34');
  });
}
