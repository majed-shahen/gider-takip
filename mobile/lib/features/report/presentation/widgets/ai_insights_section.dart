import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../data/ai_report.dart';
import '../../providers/report_providers.dart';
import 'report_card.dart';
import '../../../../core/l10n/l10n.dart';

/// "✦ AI yorumları": the saved report of [month] (no model call), or the
/// "AI raporu oluştur" button. "Yenile" makes a new one (3 a day in total).
/// [canGenerate] is false for a month without spending.
class AiInsightsSection extends ConsumerStatefulWidget {
  const AiInsightsSection({
    super.key,
    required this.month,
    required this.canGenerate,
  });

  final DateTime month;
  final bool canGenerate;

  @override
  ConsumerState<AiInsightsSection> createState() => _AiInsightsSectionState();
}

class _AiInsightsSectionState extends ConsumerState<AiInsightsSection> {
  bool _busy = false;
  String? _error;

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await ref.read(aiReportProvider(widget.month).notifier).generate();
    } on ReportException catch (e) {
      error = e.error.message;
    } on Object {
      error = ReportError.failed.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiReportProvider(widget.month));
    final report = state.value;
    final canTap = widget.canGenerate && !_busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.auto_awesome, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(context.l10n.reportAiTitle, style: AppTextStyles.bodyBold),
          ],
        ),
        const SizedBox(height: 12),
        if (state.isLoading && report == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(),
            ),
          )
        else if (state.hasError && report == null)
          _LoadError(
            onRetry: () => ref.invalidate(aiReportProvider(widget.month)),
          )
        else if (report == null) ...[
          FilledButton.icon(
            onPressed: canTap ? _generate : null,
            icon: const Icon(Icons.auto_awesome),
            label: Text(
              _busy ? context.l10n.reportPreparing : context.l10n.reportCreate,
            ),
          ),
          if (!widget.canGenerate) ...[
            const SizedBox(height: 8),
            Text(
              ReportError.noData.message,
              style: AppTextStyles.small,
              textAlign: TextAlign.center,
            ),
          ],
        ] else ...[
          for (final (i, insight) in report.insights.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            _InsightCard(insight: insight),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.reportCreatedAt(_createdLabel(report.createdAt)),
                  style: AppTextStyles.small,
                ),
              ),
              TextButton.icon(
                onPressed: canTap ? _generate : null,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
                label: Text(context.l10n.reportRefresh),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.minTouch),
                  textStyle: AppTextStyles.link,
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: AppTextStyles.small.copyWith(color: AppColors.dangerText),
          ),
        ],
      ],
    );
  }
}

/// "12 Aralık, 14:05"
String _createdLabel(DateTime at) =>
    '${formatDayMonth(at)}, ${at.hour.toString().padLeft(2, '0')}:'
    '${at.minute.toString().padLeft(2, '0')}';

/// A design card: the bold title, then the text.
class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});

  final AiInsight insight;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.control.copyWith(
      fontWeight: FontWeight.w400,
      height: 1.5,
    );
    final title = insight.title;
    return ReportCard(
      radius: AppSpacing.buttonRadius,
      padding: 14,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            if (title != null)
              TextSpan(
                text: '$title ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            TextSpan(text: insight.text),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            context.l10n.reportLoadFailed,
            style: AppTextStyles.small,
          ),
        ),
        TextButton(onPressed: onRetry, child: Text(context.l10n.commonRetry)),
      ],
    );
  }
}
