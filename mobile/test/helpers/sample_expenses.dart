import 'package:mobile/core/models/bill_type.dart';
import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/date_utils.dart';

import 'sample_bills.dart';

/// Test data: the test user's expenses in the fake backend (FakeBackend).
/// Newest first. (Moved from lib/: real users start with no expenses.)
///
/// The first three rows are the ones in docs/design/screens/Home.dc.html, and
/// the amounts add up to ₺13.680 so the balance card matches the mockup.
/// Per category they match docs/design/screens/Budget.dc.html (Market
/// ₺2.140, Yeme-İçme ₺1.290, Eğlence ₺720, Ulaşım ₺400).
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
    BillType? billType,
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
      billType: billType,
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
      owner: ExpenseOwner.shared,
      billId: sampleElektrikBillId,
      billType: BillType.elektrik,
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
      '10',
      'Sinema ve konser',
      72000,
      ExpenseCategory.eglence,
      4,
      ExpenseSource.bank,
      badge: 'Sn',
    ),
    sample(
      '11',
      'Gratis',
      49000,
      ExpenseCategory.kisiselBakim,
      6,
      ExpenseSource.receipt,
      badge: 'Gr',
    ),
    sample(
      '6',
      'Yemekhane',
      119500,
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
      owner: ExpenseOwner.shared,
      billId: sampleDogalgazBillId,
      billType: BillType.dogalgaz,
    ),
    sample(
      '8',
      'Migros',
      171030,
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
