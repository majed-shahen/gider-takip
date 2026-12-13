import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/expense_history.dart';
import 'expenses_provider.dart';
import '../../../core/providers/today_provider.dart';

class HistorySearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String query) => state = query;
}

class HistoryFilterNotifier extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() => HistoryFilter.all;

  void set(HistoryFilter filter) => state = filter;
}

final historySearchProvider = NotifierProvider<HistorySearchNotifier, String>(
  HistorySearchNotifier.new,
);

final historyFilterProvider =
    NotifierProvider<HistoryFilterNotifier, HistoryFilter>(
      HistoryFilterNotifier.new,
    );

/// The Geçmiş list: filtered by search + chip, grouped by day.
final historyGroupsProvider = Provider<List<ExpenseDayGroup>>((ref) {
  final filtered = filterExpenses(
    ref.watch(loadedExpensesProvider),
    query: ref.watch(historySearchProvider),
    filter: ref.watch(historyFilterProvider),
  );
  return groupByDay(filtered, today: ref.watch(todayProvider));
});
