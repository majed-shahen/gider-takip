import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/text_utils.dart';
import 'package:mobile/features/expenses/data/expense_history.dart';

Expense _expense(
  String title, {
  DateTime? date,
  ExpenseCategory category = ExpenseCategory.market,
  ExpenseSource source = ExpenseSource.manual,
  ExpenseOwner owner = ExpenseOwner.me,
  String? note,
}) => Expense(
  id: title,
  title: title,
  amountKurus: 1000,
  category: category,
  date: date ?? DateTime(2026, 11, 16),
  owner: owner,
  source: source,
  note: note,
);

List<String> _titles(List<Expense> list) => [for (final e in list) e.title];

void main() {
  final all = [
    _expense('BİM', source: ExpenseSource.receipt),
    _expense(
      'Kafe',
      category: ExpenseCategory.yemeIcme,
      source: ExpenseSource.bank,
    ),
    _expense(
      'Elektrik',
      category: ExpenseCategory.fatura,
      owner: ExpenseOwner.shared,
    ),
    _expense(
      'IŞIK Kırtasiye',
      category: ExpenseCategory.eglence,
      note: 'Defter ve kalem',
    ),
  ];

  group('trLower', () {
    test('uses Turkish rules for I and İ', () {
      expect(trLower('BİM'), 'bim');
      expect(trLower('IŞIK'), 'ışık');
    });
  });

  group('filterExpenses', () {
    test('each chip filter', () {
      expect(_titles(filterExpenses(all)), _titles(all));
      expect(_titles(filterExpenses(all, filter: HistoryFilter.market)), [
        'BİM',
      ]);
      expect(_titles(filterExpenses(all, filter: HistoryFilter.fatura)), [
        'Elektrik',
      ]);
      expect(_titles(filterExpenses(all, filter: HistoryFilter.bank)), [
        'Kafe',
      ]);
      expect(_titles(filterExpenses(all, filter: HistoryFilter.shared)), [
        'Elektrik',
      ]);
    });

    test('search is case-insensitive and Turkish-aware', () {
      expect(_titles(filterExpenses(all, query: 'bim')), ['BİM']);
      expect(_titles(filterExpenses(all, query: 'ışık')), ['IŞIK Kırtasiye']);
      expect(_titles(filterExpenses(all, query: 'KAFE')), ['Kafe']);
    });

    test('search matches the note too', () {
      expect(_titles(filterExpenses(all, query: 'defter')), ['IŞIK Kırtasiye']);
    });

    test('empty or blank query keeps everything', () {
      expect(filterExpenses(all, query: '').length, all.length);
      expect(filterExpenses(all, query: '   ').length, all.length);
    });

    test('search and chip filter combine', () {
      expect(
        filterExpenses(all, query: 'bim', filter: HistoryFilter.fatura),
        isEmpty,
      );
    });
  });

  group('groupByDay', () {
    final today = DateTime(2026, 11, 16, 15, 30);

    test('groups by day with Bugün / Dün / date labels, keeping order', () {
      final groups = groupByDay([
        _expense('a', date: DateTime(2026, 11, 16)),
        _expense('b', date: DateTime(2026, 11, 16)),
        _expense('c', date: DateTime(2026, 11, 15)),
        _expense('d', date: DateTime(2026, 11, 14)),
      ], today: today);

      expect(
        [for (final g in groups) g.label],
        ['Bugün', 'Dün', '14 Kasım 2026'],
      );
      expect(_titles(groups[0].expenses), ['a', 'b']);
      expect(_titles(groups[1].expenses), ['c']);
      expect(_titles(groups[2].expenses), ['d']);
    });

    test('empty list gives no groups', () {
      expect(groupByDay([], today: today), isEmpty);
    });

    test('"Dün" works across month and year boundaries', () {
      expect(dayLabel(DateTime(2026, 11, 30), DateTime(2026, 12, 1)), 'Dün');
      expect(dayLabel(DateTime(2025, 12, 31), DateTime(2026, 1, 1)), 'Dün');
    });
  });
}
