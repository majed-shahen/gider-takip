import 'dart:math';

import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';

/// In-memory seed data until Supabase is added. Newest first.
///
/// The first three rows are the ones in docs/design/screens/Home.dc.html, and
/// the amounts add up to ₺13.680 so the balance card matches the mockup.
/// Dates are relative to [now] but stay inside the current month, so the
/// monthly totals never drop to 0.
List<Expense> buildSampleExpenses(DateTime now) {
  DateTime daysAgo(int days) =>
      DateTime(now.year, now.month, max(1, now.day - days));

  Expense sample(
    String id,
    String title,
    int amountKurus,
    ExpenseCategory category,
    int days,
    ExpenseSource source, {
    String? badge,
    ExpenseOwner owner = ExpenseOwner.me,
  }) {
    return Expense(
      id: 'sample-$id',
      title: title,
      amountKurus: amountKurus,
      category: category,
      date: daysAgo(days),
      owner: owner,
      source: source,
      badge: badge,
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
      'İnternet faturası',
      34990,
      ExpenseCategory.fatura,
      5,
      ExpenseSource.manual,
      badge: 'İn',
      owner: ExpenseOwner.shared,
    ),
    sample(
      '7',
      'Yemekhane',
      120000,
      ExpenseCategory.yemeIcme,
      7,
      ExpenseSource.bank,
      badge: 'Ym',
    ),
    sample(
      '8',
      'Migros',
      306540,
      ExpenseCategory.market,
      9,
      ExpenseSource.receipt,
      badge: 'Mg',
    ),
    sample(
      '9',
      'Kira',
      750000,
      ExpenseCategory.kira,
      31,
      ExpenseSource.manual,
      badge: 'Ki',
      owner: ExpenseOwner.shared,
    ),
  ];
}
