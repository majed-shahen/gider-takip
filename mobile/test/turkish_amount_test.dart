import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/turkish_amount.dart';

/// The same cases as supabase/functions/scan-receipt/amounts_test.ts.
void main() {
  test('Turkish format: comma decimals, dot thousands', () {
    expect(parseTurkishAmount('38,50'), 3850);
    expect(parseTurkishAmount('1.234,50'), 123450);
    expect(parseTurkishAmount('1.234.567,89'), 123456789);
    expect(parseTurkishAmount('0,99'), 99);
  });

  test('one decimal digit means tens of kuruş', () {
    expect(parseTurkishAmount('38,5'), 3850);
  });

  test('printer and currency marks are ignored', () {
    expect(parseTurkishAmount('*38,50'), 3850);
    expect(parseTurkishAmount('38,50 TL'), 3850);
    expect(parseTurkishAmount('105,00TL'), 10500);
    expect(parseTurkishAmount('₺38,50'), 3850);
    expect(parseTurkishAmount('1 234,50'), 123450);
    expect(parseTurkishAmount(' 12,00 TRY '), 1200);
  });

  test('a minus sign is dropped', () {
    expect(parseTurkishAmount('-5,00'), 500);
    expect(parseTurkishAmount('−5,00'), 500); // Unicode minus
  });

  test('a dot with 1–2 digits at the end is a decimal', () {
    expect(parseTurkishAmount('38.50'), 3850);
    expect(parseTurkishAmount('1,234.50'), 123450);
  });

  test('a dot with 3 digits is thousands', () {
    expect(parseTurkishAmount('1.234'), 123400);
  });

  test('whole lira without decimals', () {
    expect(parseTurkishAmount('38'), 3800);
    expect(parseTurkishAmount('0'), 0);
  });

  test('empty or garbage → null', () {
    for (final text in [
      '',
      ' ',
      'TL',
      'abc',
      '38,5O',
      '1.23.4',
      '12,345,6',
      '--5',
      ',',
      '3,8,50',
    ]) {
      expect(parseTurkishAmount(text), isNull, reason: '"$text"');
    }
    expect(parseTurkishAmount(null), isNull);
  });

  test("above the app's limit → null", () {
    expect(parseTurkishAmount('10.000.000,00'), maxAmountKurus);
    expect(parseTurkishAmount('10.000.000,01'), isNull);
    expect(parseTurkishAmount('99999999999999999999'), isNull);
  });
}
