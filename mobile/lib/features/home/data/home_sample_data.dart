import '../../../core/theme/app_colors.dart';

/// Numbers shown on the balance card.
class HomeSummary {
  const HomeSummary({
    required this.monthLabel,
    required this.userName,
    required this.remaining,
    required this.spentRatio,
    required this.income,
    required this.expense,
  });

  final String monthLabel;
  final String userName;
  final double remaining;

  /// 0.0 – 1.0, the filled part of the progress bar.
  final double spentRatio;
  final double income;
  final double expense;
}

class RecentExpense {
  const RecentExpense({
    required this.initials,
    required this.title,
    required this.category,
    required this.source,
    required this.amount,
    required this.colors,
  });

  final String initials;
  final String title;
  final String category;

  /// Where the expense came from, e.g. "Fişten okundu", "Banka mesajı".
  final String source;

  /// Negative for spending.
  final double amount;
  final CategoryColor colors;
}

// Static sample data copied from docs/design/screens/Home.dc.html.
// Replaced by Supabase data later.

const sampleHomeSummary = HomeSummary(
  monthLabel: 'Kasım 2026',
  userName: 'Majed',
  remaining: 8320,
  spentRatio: 0.62,
  income: 22000,
  expense: 13680,
);

const sampleRecentExpenses = [
  RecentExpense(
    initials: 'ŞOK',
    title: 'ŞOK Market',
    category: 'Market',
    source: 'Fişten okundu',
    amount: -183.40,
    colors: CategoryColor.market,
  ),
  RecentExpense(
    initials: 'Kf',
    title: 'Kafe Kampüs',
    category: 'Yeme-İçme',
    source: 'Banka mesajı',
    amount: -95,
    colors: CategoryColor.yemeIcme,
  ),
  RecentExpense(
    initials: 'El',
    title: 'Elektrik faturası',
    category: 'Fatura',
    source: 'Elle eklendi',
    amount: -640,
    colors: CategoryColor.fatura,
  ),
];
