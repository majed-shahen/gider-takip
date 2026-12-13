import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/ai_report.dart';
import '../data/month_report.dart';
import '../data/report_repository.dart';
import '../../../core/providers/today_provider.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => SupabaseReportRepository(Supabase.instance.client),
);

/// The month Rapor shows; this month after every sign-in. ‹ › can't go
/// past this month or before [firstReportMonthProvider].
class ReportMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    ref.watch(userSessionProvider);
    // Back to the new month when the month changes.
    return ref.watch(currentMonthProvider);
  }

  bool get canGoBack => state.isAfter(ref.read(firstReportMonthProvider));

  bool get canGoForward => state.isBefore(ref.read(currentMonthProvider));

  void previous() {
    if (canGoBack) state = addMonths(state, -1);
  }

  void next() {
    if (canGoForward) state = addMonths(state, 1);
  }

  /// A bar of "Son 6 ay"; ignored outside the allowed months.
  void select(DateTime month) {
    month = monthStart(month);
    final first = ref.read(firstReportMonthProvider);
    if (!month.isBefore(first) &&
        !month.isAfter(ref.read(currentMonthProvider))) {
      state = month;
    }
  }
}

final reportMonthProvider = NotifierProvider<ReportMonthNotifier, DateTime>(
  ReportMonthNotifier.new,
);

/// The month of my oldest expense (‹ stops there).
final firstReportMonthProvider = Provider<DateTime>(
  (ref) => firstReportMonth(
    ref.watch(loadedExpensesProvider),
    ref.watch(currentMonthProvider),
  ),
);

/// The charts and the category list of the selected month.
final monthReportProvider = Provider<MonthReport>(
  (ref) => buildMonthReport(
    ref.watch(loadedExpensesProvider),
    ref.watch(reportMonthProvider),
  ),
);

/// The saved AI report of one month (null = none yet). Loading it never
/// calls the model; only [generate] does.
class AiReportNotifier extends AsyncNotifier<AiReport?> {
  AiReportNotifier(this.month);

  final DateTime month;

  ReportRepository get _repo => ref.read(reportRepositoryProvider);

  @override
  Future<AiReport?> build() async {
    // Reload for every user / sign-in, and after a reset.
    final session = ref.watch(userSessionProvider);
    if (session == null) return null;
    return _repo.fetch(session.$1, month);
  }

  /// "AI raporu oluştur" / "Yenile". On failure the shown report stays and
  /// the [ReportException] goes to the caller (the screen shows it).
  Future<void> generate() async {
    final report = await _repo.generate(month);
    if (ref.mounted) state = AsyncData(report);
  }
}

final aiReportProvider =
    AsyncNotifierProvider.family<AiReportNotifier, AiReport?, DateTime>(
      AiReportNotifier.new,
    );
