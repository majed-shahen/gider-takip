import 'package:flutter/foundation.dart' show listEquals;

import '../../../core/utils/date_format.dart';
import '../../../core/l10n/l10n.dart';

/// When bill reminders arrive (task 40), saved on the profile
/// (profiles.reminder_*, migration 0021, which checks the same rules).
///
/// Starting [daysBefore] days before the due day, one every [everyDays]
/// days, and always on the due day itself; at each of [times].
class ReminderSettings {
  const ReminderSettings({
    required this.daysBefore,
    required this.everyDays,
    required this.times,
  });

  /// The old fixed rule: 3 days before and on the due day, at 10:00.
  static const defaults = ReminderSettings(
    daysBefore: 3,
    everyDays: 3,
    times: [10 * 60],
  );

  static const minDaysBefore = 1;
  static const maxDaysBefore = 14;
  static const minEveryDays = 1;
  static const maxEveryDays = 7;
  static const maxTimes = 3;

  /// Minutes are chosen in 5-minute steps.
  static const minuteStep = 5;

  final int daysBefore;
  final int everyDays;

  /// Minutes after midnight (600 = 10:00), sorted when saved.
  final List<int> times;

  ReminderSettings copyWith({
    int? daysBefore,
    int? everyDays,
    List<int>? times,
  }) => ReminderSettings(
    daysBefore: daysBefore ?? this.daysBefore,
    everyDays: everyDays ?? this.everyDays,
    times: times ?? this.times,
  );

  /// The same settings with [times] sorted (how they are saved).
  ReminderSettings sorted() => copyWith(times: [...times]..sort());

  /// Null when valid, otherwise a short Turkish reason.
  String? validate() {
    if (daysBefore < minDaysBefore || daysBefore > maxDaysBefore) {
      return currentL10n.reminderErrorDays;
    }
    if (everyDays < minEveryDays ||
        everyDays > maxEveryDays ||
        everyDays > daysBefore) {
      return currentL10n.reminderErrorEvery;
    }
    if (times.isEmpty || times.length > maxTimes) {
      return currentL10n.reminderErrorTimes;
    }
    for (final t in times) {
      if (t < 0 || t >= 24 * 60 || t % minuteStep != 0) {
        return currentL10n.reminderErrorBadTime;
      }
    }
    if (times.toSet().length != times.length) {
      return currentL10n.reminderErrorSameTime;
    }
    return null;
  }

  bool get isValid => validate() == null;

  /// The days a bill due on [due] is reminded on, oldest first: due −
  /// [daysBefore], then every [everyDays] days, and the due day. DateTime
  /// rolls back over month and year ends by itself (Mar 1 − 3 = Feb 26).
  List<DateTime> billDays(DateTime due) => [
    for (var back = daysBefore; back > 0; back -= everyDays)
      DateTime(due.year, due.month, due.day - back),
    DateTime(due.year, due.month, due.day),
  ];

  /// "10 gün önce · 2 günde bir · 09:00, 20:00" (Profil).
  String get summary => currentL10n.reminderSummary(
    daysBefore,
    everyDays,
    sorted().times.map(formatReminderTime).join(', '),
  );

  /// "Son ödeme 20 Aralık ise: 10, 12, 14, 16, 18, 20 Aralık · 09:00 ve
  /// 20:00". Days in two months name each month ("28, 30 Kasım, 2 Aralık").
  String previewText(DateTime due) {
    final days = billDays(due);
    final parts = <String>[];
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      final lastOfMonth = i == days.length - 1 || days[i + 1].month != d.month;
      parts.add(lastOfMonth ? formatDayMonth(d) : '${d.day}');
    }
    return currentL10n.reminderPreview(
      formatDayMonth(due),
      parts.join(', '),
      joinTimes(sorted().times),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReminderSettings &&
      other.daysBefore == daysBefore &&
      other.everyDays == everyDays &&
      listEquals(other.times, times);

  @override
  int get hashCode => Object.hash(daysBefore, everyDays, Object.hashAll(times));
}

/// 540 → "09:00".
String formatReminderTime(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// "09:00", "09:00 ve 20:00", "09:00, 13:00 ve 20:00".
String joinTimes(List<int> times) {
  final texts = times.map(formatReminderTime).toList();
  if (texts.length == 1) return texts.single;
  return currentL10n.commonListAnd(
    texts.sublist(0, texts.length - 1).join(', '),
    texts.last,
  );
}
