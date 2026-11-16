import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/date_utils.dart';
import '../../bills/data/sample_bills.dart';

/// In-memory seed data until Supabase is added. Newest first.
///
/// The first three rows are the ones in docs/design/screens/Home.dc.html, and
/// the amounts add up to ₺13.680 so the balance card matches the mockup.
/// Elektrik, Doğalgaz and Kira are linked to the seed bills / rent in
/// features/bills/data/sample_bills.dart.
/// Dates are relative to [now] but stay inside the current month, so the
/// monthly totals never drop to 0.
List<Expense> buildSampleExpenses(DateTime now) {
  Expense sample(
    String id,
    String title,
    int amountKurus,
    ExpenseCategory category,
    int daysAgo,
    ExpenseSource source, {
    String? badge,
    ExpenseOwner owner = ExpenseOwner.me,
    String? billId,
    String? recurringId,
  }) {
    return Expense(
      id: 'sample-$id',
      title: title,
      amountKurus: amountKurus,
      category: category,
      date: dayInThisMonth(now, -daysAgo),
      owner: owner,
      source: source,
      badge: badge,
      billId: billId,
      recurringId: recurringId,
    );
  }

  return [
    sample(
      '1',
      'ŞOK Market',
      18340,
      ExpenseCategory.market,
      0,
      ExpenseSource.receipt,
      badge: 'ŞOK',
    ),
    sample(
      '2',
      'Kafe Kampüs',
      9500,
      ExpenseCategory.yemeIcme,
      0,
      ExpenseSource.bank,
      badge: 'Kf',
    ),
    sample(
      '3',
      'Elektrik faturası',
      64000,
      ExpenseCategory.fatura,
      1,
      ExpenseSource.manual,
      badge: 'El',
      owner: ExpenseOwner.shared,
      billId: sampleElektrikBillId,
    ),
    sample(
      '4',
      'BİM',
      24630,
      ExpenseCategory.market,
      2,
      ExpenseSource.receipt,
      badge: 'BİM',
    ),
    sample(
      '5',
      'Kentkart',
      40000,
      ExpenseCategory.ulasim,
      3,
      ExpenseSource.bank,
      badge: 'Kk',
    ),
    sample(
      '6',
      'Yemekhane',
      120000,
      ExpenseCategory.yemeIcme,
      7,
      ExpenseSource.bank,
      badge: 'Ym',
    ),
    sample(
      '7',
      'Doğalgaz faturası',
      50000,
      ExpenseCategory.fatura,
      8,
      ExpenseSource.manual,
      badge: 'Dğ',
      owner: ExpenseOwner.shared,
      billId: sampleDogalgazBillId,
    ),
    sample(
      '8',
      'Migros',
      291530,
      ExpenseCategory.market,
      9,
      ExpenseSource.receipt,
      badge: 'Mg',
    ),
    // Day 1 of the month, generated from the seed rent.
    sample(
      '9',
      'Kira',
      750000,
      ExpenseCategory.kira,
      31,
      ExpenseSource.manual,
      badge: 'Ki',
      owner: ExpenseOwner.shared,
      recurringId: sampleRentId,
    ),
  ];
}
