import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/notifications/data/reminder_settings.dart';

ReminderSettings settings(int days, int every, List<int> times) =>
    ReminderSettings(daysBefore: days, everyDays: every, times: times);

void main() {
  group('validate (the same rules as migration 0021)', () {
    test('the defaults and the limits are valid', () {
      expect(ReminderSettings.defaults.isValid, isTrue);
      expect(settings(14, 7, [0, 715, 1435]).isValid, isTrue);
      expect(settings(1, 1, [600]).isValid, isTrue);
    });

    test('days before: 1–14', () {
      expect(settings(0, 1, [600]).isValid, isFalse);
      expect(settings(15, 1, [600]).isValid, isFalse);
    });

    test('every: 1–7 and not above days before', () {
      expect(settings(10, 0, [600]).isValid, isFalse);
      expect(settings(14, 8, [600]).isValid, isFalse);
      expect(settings(3, 4, [600]).isValid, isFalse);
    });

    test('times: 1–3, different, in 5-minute steps', () {
      expect(settings(3, 3, []).isValid, isFalse);
      expect(settings(3, 3, [540, 600, 660, 720]).isValid, isFalse);
      expect(
        settings(3, 3, [540, 540]).validate(),
        'Aynı saat iki kez seçilemez.',
      );
      expect(settings(3, 3, [547]).isValid, isFalse);
      expect(settings(3, 3, [1440]).isValid, isFalse);
    });
  });

  test('summary (Profil)', () {
    expect(
      ReminderSettings.defaults.summary,
      '3 gün önce · 3 günde bir · 10:00',
    );
    expect(
      settings(10, 2, [1200, 540]).summary,
      '10 gün önce · 2 günde bir · 09:00, 20:00',
    );
  });

  group('previewText', () {
    test('one month, two times', () {
      expect(
        settings(10, 2, [1200, 540]).previewText(DateTime(2026, 12, 20)),
        'Son ödeme 20 Aralık ise: 10, 12, 14, 16, 18, 20 Aralık · '
        '09:00 ve 20:00',
      );
    });

    test('the defaults: 3 before and the due day', () {
      expect(
        ReminderSettings.defaults.previewText(DateTime(2026, 12, 20)),
        'Son ödeme 20 Aralık ise: 17, 20 Aralık · 10:00',
      );
    });

    test('two months name each month; three times', () {
      expect(
        settings(5, 2, [540, 780, 1200]).previewText(DateTime(2027, 3, 1)),
        'Son ödeme 1 Mart ise: 24, 26, 28 Şubat, 1 Mart · '
        '09:00, 13:00 ve 20:00',
      );
    });
  });
}
