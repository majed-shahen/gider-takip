import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/bills/data/due_status.dart';

void main() {
  final today = DateTime(2026, 11, 16, 18, 45);

  DueStatus status(DateTime due, {DateTime? paidAt}) =>
      dueStatus(dueDate: due, paidAt: paidAt, today: today);

  test('paid wins over the due date', () {
    final s = status(DateTime(2026, 11, 1), paidAt: DateTime(2026, 11, 2));
    expect(s.kind, DueStatusKind.paid);
    expect(s.label, 'Ödendi');
  });

  test('upcoming shows days left', () {
    final s = status(DateTime(2026, 11, 19));
    expect(s.kind, DueStatusKind.upcoming);
    expect(s.label, '3 gün kaldı');
    expect(status(DateTime(2026, 11, 25)).label, '9 gün kaldı');
  });

  test('due today', () {
    final s = status(DateTime(2026, 11, 16));
    expect(s.kind, DueStatusKind.upcoming);
    expect(s.label, 'Bugün son gün');
  });

  test('overdue', () {
    final s = status(DateTime(2026, 11, 15));
    expect(s.kind, DueStatusKind.overdue);
    expect(s.label, 'Gecikti');
  });

  test('time of day is ignored', () {
    // Due tomorrow at 00:30, now is 18:45 → still "1 gün kaldı".
    expect(status(DateTime(2026, 11, 17, 0, 30)).label, '1 gün kaldı');
    // Due earlier today → today, not overdue.
    expect(status(DateTime(2026, 11, 16, 9)).label, 'Bugün son gün');
  });

  test('counts across month boundaries', () {
    expect(
      dueStatus(
        dueDate: DateTime(2026, 12, 2),
        paidAt: null,
        today: DateTime(2026, 11, 30),
      ).label,
      '2 gün kaldı',
    );
  });
}
