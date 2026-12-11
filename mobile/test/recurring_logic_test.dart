import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/text_utils.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';

RecurringExpense _rent({int day = 1}) => RecurringExpense(
  id: 'rent',
  title: 'Ev kirası',
  amountKurus: 750000,
  dayOfMonth: day,
  category: ExpenseCategory.kira,
  owner: ExpenseOwner.shared,
);

void main() {
  group('missingRecurringExpenses', () {
    test('creates this month\'s expense once the day has come', () {
      final created = missingRecurringExpenses(
        [_rent(day: 5)],
        [],
        DateTime(2026, 11, 16),
      );

      expect(created, hasLength(1));
      final e = created.single;
      expect(e.recurringId, 'rent');
      expect(e.amountKurus, 750000);
      expect(e.category, ExpenseCategory.kira);
      expect(e.date, DateTime(2026, 11, 5));
    });

    test('creates it on the due day itself', () {
      expect(
        missingRecurringExpenses([_rent(day: 16)], [], DateTime(2026, 11, 16)),
        hasLength(1),
      );
    });

    test('nothing before the due day', () {
      expect(
        missingRecurringExpenses([_rent(day: 20)], [], DateTime(2026, 11, 16)),
        isEmpty,
      );
    });

    test('no duplicate when this month already has one', () {
      final today = DateTime(2026, 11, 16);
      final first = missingRecurringExpenses([_rent()], [], today);
      final second = missingRecurringExpenses([_rent()], first, today);
      expect(second, isEmpty);
    });

    test('month change: December gets its own, once', () {
      final november = missingRecurringExpenses(
        [_rent()],
        [],
        DateTime(2026, 11, 16),
      );

      final december = missingRecurringExpenses(
        [_rent()],
        november,
        DateTime(2026, 12, 1),
      );
      expect(december, hasLength(1));
      expect(december.single.date, DateTime(2026, 12, 1));
      expect(december.single.id, isNot(november.single.id));

      // Opening the app again in December adds nothing.
      expect(
        missingRecurringExpenses(
          [_rent()],
          [...november, ...december],
          DateTime(2026, 12, 20),
        ),
        isEmpty,
      );
    });

    test('year change works too', () {
      final december = missingRecurringExpenses(
        [_rent()],
        [],
        DateTime(2026, 12, 3),
      );
      final january = missingRecurringExpenses(
        [_rent()],
        december,
        DateTime(2027, 1, 1),
      );
      expect(january.single.date, DateTime(2027, 1, 1));
    });

    test('day 31 falls on the last day of shorter months', () {
      expect(dueDateInMonth(_rent(day: 31), 2026, 2), DateTime(2026, 2, 28));
      expect(dueDateInMonth(_rent(day: 31), 2028, 2), DateTime(2028, 2, 29));
      expect(
        missingRecurringExpenses(
          [_rent(day: 31)],
          [],
          DateTime(2026, 2, 28),
        ).single.date,
        DateTime(2026, 2, 28),
      );
    });

    test('an expense from a different recurring item does not count', () {
      final other = missingRecurringExpenses(
        [
          const RecurringExpense(
            id: 'netflix',
            title: 'Netflix',
            amountKurus: 19999,
            dayOfMonth: 1,
            category: ExpenseCategory.eglence,
            owner: ExpenseOwner.me,
          ),
        ],
        [],
        DateTime(2026, 11, 16),
      );
      expect(
        missingRecurringExpenses([_rent()], other, DateTime(2026, 11, 16)),
        hasLength(1),
      );
    });
  });

  test('dayOfMonthLabel uses Turkish suffixes', () {
    expect(dayOfMonthLabel(1), "Her ayın 1'i");
    expect(
      [
        for (final d in [2, 3, 4, 5, 6, 7, 8, 9]) trNumberSuffix(d),
      ],
      ["2'si", "3'ü", "4'ü", "5'i", "6'sı", "7'si", "8'i", "9'u"],
    );
    expect(
      [
        for (final d in [10, 11, 16, 20, 23, 29, 30, 31]) trNumberSuffix(d),
      ],
      ["10'u", "11'i", "16'sı", "20'si", "23'ü", "29'u", "30'u", "31'i"],
    );
  });

  test('a paid bill\'s expense carries the bill type, no text badge', () {
    final bill = Bill(
      id: 'b1',
      type: BillType.su,
      amountKurus: 21000,
      dueDate: DateTime(2026, 12, 5),
      owner: ExpenseOwner.me,
    );
    final e = expenseForPaidBill(bill, DateTime(2026, 12, 3, 14), id: 'e1');
    expect(e.billId, 'b1');
    expect(e.billType, BillType.su);
    expect(e.badge, isNull);
    expect(e.category, ExpenseCategory.fatura);
  });
}
