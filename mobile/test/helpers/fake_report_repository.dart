import 'package:mobile/features/report/data/ai_report.dart';
import 'package:mobile/features/report/data/report_repository.dart';

import 'fake_data_repositories.dart' show FakeCalls;

/// Stand-in for ai_insights + the monthly-report Edge Function: saved
/// reports per user and month, and the server's limit of 3 a day.
class FakeReportRepository with FakeCalls implements ReportRepository {
  FakeReportRepository({required this.currentUserId});

  final String? Function() currentUserId;

  /// Saved reports: "userId|2026-11-01" → report.
  final saved = <String, AiReport>{};

  /// How many times the function was called (= model calls).
  int generateCalls = 0;

  /// Generations left today (claim_ai_report_run).
  int runsLeft = 3;

  /// What the next generation returns.
  List<AiInsight> nextInsights = const [
    AiInsight(
      kind: InsightKind.trend,
      title: 'Kafe harcaman arttı.',
      text: 'Yeme-İçme geçen aya göre ₺340 fazla.',
    ),
    AiInsight(
      kind: InsightKind.saving,
      title: 'Market tasarrufu.',
      text: 'Market harcaman %12 düştü.',
    ),
  ];

  static String _key(String userId, DateTime month) =>
      '$userId|${monthKey(month)}';

  @override
  Future<AiReport?> fetch(String userId, DateTime month) async {
    await before();
    return saved[_key(userId, month)];
  }

  @override
  Future<AiReport> generate(DateTime month) async {
    await before();
    generateCalls++;
    final userId = currentUserId();
    if (userId == null) throw const ReportException(ReportError.failed);
    if (runsLeft == 0) throw const ReportException(ReportError.dailyLimit);
    runsLeft--;
    final report = AiReport(
      month: month,
      insights: nextInsights,
      createdAt: DateTime(2026, 12, 12, 14, 5),
    );
    saved[_key(userId, month)] = report;
    return report;
  }

  /// reset_personal_data deletes my AI reports (not the daily count).
  void deleteOf(String userId) =>
      saved.removeWhere((key, _) => key.startsWith('$userId|'));
}
