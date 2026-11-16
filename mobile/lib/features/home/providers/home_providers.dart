import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/home_sample_data.dart';

// Return static sample data for now. When Supabase is added only these
// providers change; the Home screen keeps reading them the same way.

final homeSummaryProvider = Provider<HomeSummary>((ref) => sampleHomeSummary);

final recentExpensesProvider = Provider<List<RecentExpense>>(
  (ref) => sampleRecentExpenses,
);
