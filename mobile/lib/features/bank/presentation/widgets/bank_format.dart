import '../../../../core/utils/date_format.dart';

/// "14:32"
String timeLabel(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:'
    '${at.minute.toString().padLeft(2, '0')}';

/// "8 Aralık 15:58"; just "8 Aralık" when the SMS had no time (midnight).
String bankDateLabel(DateTime at) => at.hour == 0 && at.minute == 0
    ? formatTrDayMonth(at)
    : '${formatTrDayMonth(at)} ${timeLabel(at)}';
