import '../../../core/l10n/l10n.dart';

enum DueStatusKind { paid, upcoming, overdue }

class DueStatus {
  const DueStatus(this.kind, this.label);

  final DueStatusKind kind;

  /// "Ödendi", "3 gün kaldı", "Bugün son gün" or "Gecikti".
  final String label;
}

/// Status of something due on [dueDate]. Only the day counts, not the time.
DueStatus dueStatus({
  required DateTime dueDate,
  required DateTime? paidAt,
  required DateTime today,
}) {
  if (paidAt != null) {
    return DueStatus(DueStatusKind.paid, currentL10n.ledgerPaid);
  }

  // Compare as UTC dates: a daylight-saving day has 23 or 25 hours, which
  // would make inDays off by one.
  DateTime utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final daysLeft = utcDay(dueDate).difference(utcDay(today)).inDays;
  if (daysLeft < 0) {
    return DueStatus(DueStatusKind.overdue, currentL10n.dueOverdue);
  }
  if (daysLeft == 0) {
    return DueStatus(DueStatusKind.upcoming, currentL10n.dueToday);
  }
  return DueStatus(DueStatusKind.upcoming, currentL10n.dueDaysLeft(daysLeft));
}
