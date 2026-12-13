import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/past_month_dialog.dart';

void main() {
  final now = DateTime(2026, 12, 13);

  test('isPastMonth: an earlier month or year', () {
    expect(isPastMonth(DateTime(2026, 11, 30), now), isTrue);
    expect(isPastMonth(DateTime(2025, 12, 31), now), isTrue);
    expect(isPastMonth(DateTime(2026, 12, 1), now), isFalse);
    expect(isPastMonth(DateTime(2027, 1, 1), now), isFalse);
  });

  test('the title names the year only for another year', () {
    expect(
      pastMonthTitle('fiş', DateTime(2026, 11, 25), now),
      'Bu fiş 25 Kasım tarihli.',
    );
    expect(
      pastMonthTitle('harcama', DateTime(2024, 11, 25), now),
      'Bu harcama 25 Kasım 2024 tarihli.',
    );
  });

  test("the month's dative suffix follows vowel harmony", () {
    String label(int month) =>
        pastMonthOriginalLabel(DateTime(2026, month), now);
    expect(label(11), "Kasım'a kaydet");
    expect(label(9), "Eylül'e kaydet");
    expect(label(10), "Ekim'e kaydet");
    expect(label(1), "Ocak'a kaydet");
    expect(pastMonthOriginalLabel(DateTime(2025, 11), now), 'O tarihe kaydet');
  });
}
