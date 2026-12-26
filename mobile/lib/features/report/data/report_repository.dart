import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/utils/debug_log.dart';
import '../../scan/data/receipt_repository.dart' show functionErrorCode;
import 'ai_report.dart';

/// The saved AI reports (ai_insights) and the monthly-report Edge Function.
/// The app uses [SupabaseReportRepository]; tests use a fake.
abstract class ReportRepository {
  /// The saved report of [month], or null when there is none yet.
  Future<AiReport?> fetch(String userId, DateTime month);

  /// Asks monthly-report for a new report of [month] (it saves it too).
  /// Counts toward the daily limit of 3. Throws [ReportException].
  Future<AiReport> generate(DateTime month);
}

class SupabaseReportRepository implements ReportRepository {
  SupabaseReportRepository(this._db);

  final SupabaseClient _db;

  static const _function = 'monthly-report';

  @override
  Future<AiReport?> fetch(String userId, DateTime month) =>
      logErrors('ReportRepository.fetch', () async {
        final rows = await _db
            .from('ai_insights')
            .select('kind, title, text, created_at')
            .eq('user_id', userId)
            .eq('month', monthKey(month))
            .order('position');
        if (rows.isEmpty) return null;
        return AiReport(
          month: month,
          insights: [for (final row in rows) AiInsight.fromJson(row)],
          createdAt: DateTime.parse(rows.first['created_at'] as String)
              .toLocal(),
        );
      });

  @override
  Future<AiReport> generate(DateTime month) =>
      logErrors('ReportRepository.generate', () async {
        final Object? data;
        try {
          final response = await _db.functions.invoke(
            _function,
            body: reportRequestBody(month),
          );
          data = response.data;
        } on FunctionException catch (error) {
          throw ReportException(reportErrorFromCode(functionErrorCode(error)));
        } catch (error) {
          throw ReportException(
            isNetworkError(error) ? ReportError.network : ReportError.failed,
          );
        }
        return parseReportAnswer(data, month);
      });
}

/// What monthly-report gets: the month and the app's language, so the cards
/// are written in it (task 51c). A saved report keeps its language until
/// "Yenile".
Map<String, String> reportRequestBody(DateTime month) => {
  'month': monthKey(month),
  'language': appLanguage.code,
};

/// The function's 200 answer → [AiReport]. Anything else is a failure.
AiReport parseReportAnswer(Object? data, DateTime month) {
  try {
    final json = (data as Map).cast<String, dynamic>();
    final insights = [
      for (final item in json['insights'] as List)
        AiInsight.fromJson((item as Map).cast<String, dynamic>()),
    ];
    if (insights.isEmpty) throw const FormatException('no insights');
    return AiReport(
      month: month,
      insights: insights,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  } on Object {
    throw const ReportException(ReportError.failed);
  }
}
