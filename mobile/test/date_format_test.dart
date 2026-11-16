import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/date_format.dart';

void main() {
  test('formats dates in Turkish', () {
    expect(formatTrDate(DateTime(2026, 11, 16)), '16 Kasım 2026');
    expect(formatTrDate(DateTime(2026, 2, 1)), '1 Şubat 2026');
    expect(formatTrMonth(DateTime(2026, 8, 30)), 'Ağustos 2026');
  });
}
