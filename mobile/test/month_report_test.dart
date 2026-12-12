import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/report/data/month_report.dart';

const _market = ExpenseCategory.market;
const _kira = ExpenseCategory.kira;
const _yemeIcme = ExpenseCategory.yemeIcme;
const _diger = ExpenseCategory.diger;
const _temizlik = ExpenseCategory.temizlik;

var _n = 0;

Expense _expense(
  int kurus,
  ExpenseCategory category,
  DateTime date, {
  int? shareKurus,
  String? groupId,
  List<CategoryItem> items = const [],
}) => Expense(
  id: 'e${_n++}',
  title: 'Test',
  amountKurus: kurus,
  category: category,
  date: date,
  owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
  source: items.isEmpty ? ExpenseSource.manual : ExpenseSource.receipt,
  groupId: groupId,
  shareKurus: shareKurus,
  receiptItems: items,
);

/// The same numbers as supabase/functions/monthly-report/report_test.ts,
/// so the app and the AI report agree.
List<Expense> _fixture() => [
  _expense(600000, _kira, DateTime(2026, 11, 1)),
  _expense(250000, _market, DateTime(2026, 11, 15)),
  _expense(120000, _yemeIcme, DateTime(2026, 11, 30, 23, 59)),
  _expense(30000, _diger, DateTime(2026, 11, 20)),
  _expense(600000, _kira, DateTime(2026, 10, 1)),
  _expense(300000, _market, DateTime(2026, 10, 10)),
  _expense(80000, _yemeIcme, DateTime(2026, 10, 31, 23, 59)),
];

void main() {
  final november = DateTime(2026, 11);

  test('totals, category share and change against last month', () {
    final report = buildMonthReport(_fixture(), november);

    expect(report.totalKurus, 1000000);
    expect(report.previousTotalKurus, 980000);
    expect(report.direction, ChangeDirection.up);
    expect(report.changePercent, 2);

    expect(
      [for (final l in report.categories) l.category],
      [_kira, _market, _yemeIcme, _diger],
    );
    final market = report.categories[1];
    expect(market.percentOfMonth, 25);
    expect(market.direction, ChangeDirection.down);
    expect(market.changePercent, 17);
    expect(changeLabel(market.direction, market.changePercent), '↓ %17');

    final kafe = report.categories[2];
    expect(changeLabel(kafe.direction, kafe.changePercent), '↑ %50');

    final kira = report.categories[0];
    expect(kira.percentOfMonth, 60);
    expect(changeLabel(kira.direction, kira.changePercent), 'Aynı');

    // Nothing last month: "Yeni", no percent.
    final other = report.categories[3];
    expect(other.direction, ChangeDirection.isNew);
    expect(other.changePercent, isNull);
    expect(changeLabel(other.direction, other.changePercent), 'Yeni');
  });

  test('a shared expense counts only my share', () {
    final report = buildMonthReport([
      // ₺640 bill split three ways: my share ₺213,34.
      _expense(
        64000,
        _market,
        DateTime(2026, 11, 5),
        shareKurus: 21334,
        groupId: 'g1',
      ),
      _expense(10000, _market, DateTime(2026, 11, 6)),
    ], november);

    expect(report.totalKurus, 31334);
    expect(report.categories.single.kurus, 31334);
  });

  test('a receipt counts per item category (task 30 rule)', () {
    final report = buildMonthReport([
      _expense(
        21840,
        _market,
        DateTime(2026, 11, 5),
        items: [
          (category: _market, totalKurus: 3850),
          (category: _temizlik, totalKurus: 12990),
          (category: ExpenseCategory.kisiselBakim, totalKurus: 5000),
        ],
      ),
    ], november);

    expect(
      {for (final l in report.categories) l.category: l.kurus},
      {_temizlik: 12990, ExpenseCategory.kisiselBakim: 5000, _market: 3850},
    );
    expect(report.totalKurus, 21840);
  });

  test('"Son 6 ay" has the 5 months before and the month itself', () {
    final report = buildMonthReport([
      ..._fixture(),
      _expense(50000, _market, DateTime(2026, 6, 30)),
      _expense(70000, _market, DateTime(2026, 5, 31)), // 7 months back
    ], november);

    expect(
      [for (final t in report.lastSixMonths) t.month.month],
      [6, 7, 8, 9, 10, 11],
    );
    expect(
      [for (final t in report.lastSixMonths) t.kurus],
      [50000, 0, 0, 0, 980000, 1000000],
    );
  });

  test('month boundaries: the last minute of a month stays in it', () {
    final report = buildMonthReport([
      _expense(100, _market, DateTime(2026, 10, 31, 23, 59)),
      _expense(200, _market, DateTime(2026, 11, 1)),
      _expense(400, _market, DateTime(2026, 12, 1)),
    ], november);
    expect(report.totalKurus, 200);
    expect(report.previousTotalKurus, 100);
  });

  test('the year changes between December and January', () {
    final report = buildMonthReport([
      _expense(1000, _market, DateTime(2025, 12, 15)),
      _expense(500, _market, DateTime(2026, 1, 15)),
    ], DateTime(2026, 1));
    expect(report.previousTotalKurus, 1000);
    expect(report.direction, ChangeDirection.down);
    expect(report.changePercent, 50);
    expect(report.lastSixMonths.first.month, DateTime(2025, 8));
  });

  test('an empty month', () {
    final report = buildMonthReport(_fixture(), DateTime(2026, 9));
    expect(report.isEmpty, isTrue);
    expect(report.categories, isEmpty);
  });

  test('rounding: half up, integers only', () {
    expect(roundedPercent(1, 3), 33);
    expect(roundedPercent(1, 8), 13);
    expect(roundedPercent(2, 3), 67);
    expect(roundedPercent(1, 200), 1);
    expect(roundedPercent(1, 201), 0);
  });

  test('the first month is the month of the oldest expense', () {
    final today = DateTime(2026, 12, 12);
    expect(firstReportMonth(_fixture(), today), DateTime(2026, 10));
    expect(firstReportMonth(const [], today), DateTime(2026, 12));
  });
}
