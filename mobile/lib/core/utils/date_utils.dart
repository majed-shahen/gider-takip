/// [d] at midnight, so only the day counts in comparisons.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Number of days in [month] of [year] (handles leap years).
/// Day 0 of the next month is the last day of this month.
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// The day [offsetDays] from [now] (negative = in the past), clamped to the
/// current month. Used by seed data so it always falls in "this month".
DateTime dayInThisMonth(DateTime now, int offsetDays) {
  final day = (now.day + offsetDays).clamp(1, daysInMonth(now.year, now.month));
  return DateTime(now.year, now.month, day);
}
