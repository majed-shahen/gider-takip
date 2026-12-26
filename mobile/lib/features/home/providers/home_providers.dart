import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/expense.dart';
import '../../../core/utils/date_format.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../profile/providers/language_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../../../core/providers/today_provider.dart';

/// Numbers shown on the balance card. Money is in kuruş.
class HomeSummary {
  const HomeSummary({
    required this.monthLabel,
    required this.userName,
    required this.remainingKurus,
    required this.spentRatio,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final String monthLabel;
  final String userName;
  final int remainingKurus;

  /// 0.0 – 1.0, the filled part of the progress bar.
  final double spentRatio;
  final int incomeKurus;
  final int expenseKurus;
}

final homeSummaryProvider = Provider<HomeSummary>((ref) {
  final now = ref.watch(currentMonthProvider);
  // The month name follows the language (task 51).
  ref.watch(appLanguageProvider);
  final income = ref.watch(monthlyIncomeProvider);
  final spent = ref.watch(monthlySpentProvider);

  return HomeSummary(
    monthLabel: formatMonth(now),
    userName: ref.watch(displayNameProvider),
    remainingKurus: income - spent,
    spentRatio: income == 0 ? 0 : (spent / income).clamp(0.0, 1.0),
    incomeKurus: income,
    expenseKurus: spent,
  );
});

/// The three newest expenses for "Son harcamalar".
final recentExpensesProvider = Provider<List<Expense>>(
  (ref) => ref.watch(loadedExpensesProvider).take(3).toList(),
);
