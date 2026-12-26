import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/number_stepper.dart';
import '../../../core/widgets/save_button.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/reminder_settings.dart';
import '../providers/notification_providers.dart';
import '../../../core/l10n/l10n.dart';

/// "Hatırlatma ayarları" (task 40): when bill reminders arrive. Saved on
/// the profile; the reminders are rescheduled at once (reminderSyncProvider).
Future<void> showReminderSettingsSheet(BuildContext context) =>
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => const _ReminderSettingsSheet(),
    );

/// Keys for tests.
const reminderDaysKey = Key('reminder-days');
const reminderEveryKey = Key('reminder-every');
Key reminderHourKey(int i) => Key('reminder-hour-$i');
Key reminderMinuteKey(int i) => Key('reminder-minute-$i');

class _ReminderSettingsSheet extends ConsumerStatefulWidget {
  const _ReminderSettingsSheet();

  @override
  ConsumerState<_ReminderSettingsSheet> createState() =>
      _ReminderSettingsSheetState();
}

class _ReminderSettingsSheetState
    extends ConsumerState<_ReminderSettingsSheet> {
  late ReminderSettings _settings = ref.read(reminderSettingsProvider);
  bool _saving = false;
  String? _error;

  void _change(ReminderSettings next) => setState(() {
    _settings = next;
    _error = null;
  });

  /// "Kaç günde bir" can't be more than "Kaç gün önce": it follows it down.
  void _setDaysBefore(int days) => _change(
    _settings.copyWith(
      daysBefore: days,
      everyDays: _settings.everyDays > days ? days : null,
    ),
  );

  void _setTime(int index, int minutes) => _change(
    _settings.copyWith(times: [..._settings.times]..[index] = minutes),
  );

  void _removeTime(int index) =>
      _change(_settings.copyWith(times: [..._settings.times]..removeAt(index)));

  /// The first whole hour after the last time that isn't taken yet.
  void _addTime() {
    final times = _settings.times;
    var next = (times.last ~/ 60 + 1) % 24 * 60;
    while (times.contains(next)) {
      next = (next + 60) % (24 * 60);
    }
    _change(_settings.copyWith(times: [...times, next]));
  }

  Future<void> _save() async {
    if (_saving || !_settings.isValid) return;
    setState(() => _saving = true);
    final saved = await ref
        .read(profileProvider.notifier)
        .setReminderSettings(_settings);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = saveErrorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    final invalid = s.validate();
    final now = ref.read(turkeyNowProvider)();
    // A sample due day: the 20th of this month.
    final sampleDue = DateTime(now.year, now.month, 20);

    // Keyboard and navigation bar space: showAppBottomSheet.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.reminderSettingsTitle,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Row(
            children: [
              Expanded(
                child: _Panel(
                  label: context.l10n.reminderDaysBefore,
                  child: NumberStepper(
                    key: reminderDaysKey,
                    value: s.daysBefore,
                    min: ReminderSettings.minDaysBefore,
                    max: ReminderSettings.maxDaysBefore,
                    onChanged: _setDaysBefore,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Panel(
                  label: context.l10n.reminderEvery,
                  child: NumberStepper(
                    key: reminderEveryKey,
                    value: s.everyDays,
                    min: ReminderSettings.minEveryDays,
                    max: s.daysBefore < ReminderSettings.maxEveryDays
                        ? s.daysBefore
                        : ReminderSettings.maxEveryDays,
                    onChanged: (v) => _change(s.copyWith(everyDays: v)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Panel(
            label: context.l10n.reminderTimes,
            child: Column(
              children: [
                for (var i = 0; i < s.times.length; i++)
                  _TimeRow(
                    index: i,
                    minutes: s.times[i],
                    onChanged: (m) => _setTime(i, m),
                    onRemove: s.times.length > 1 ? () => _removeTime(i) : null,
                  ),
                if (s.times.length < ReminderSettings.maxTimes)
                  TextButton.icon(
                    onPressed: _addTime,
                    icon: const Icon(Icons.add),
                    label: Text(context.l10n.reminderAddTime),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
            ),
            child: Text(
              s.previewText(sampleDue),
              style: AppTextStyles.small.copyWith(color: AppColors.primaryDark),
            ),
          ),
          if (invalid != null || _error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error ?? invalid!,
              style: AppTextStyles.small.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.l10n.commonCancel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SaveButton(
                  onPressed: invalid == null ? _save : null,
                  saving: _saving,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A labelled box, like the panels of a clock app's alarm editor.
class _Panel extends StatelessWidget {
  const _Panel({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(label, style: AppTextStyles.label),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// HH : MM with ▲/▼ each (minutes in 5-minute steps, both wrap), and ✕.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.index,
    required this.minutes,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final int minutes;
  final ValueChanged<int> onChanged;

  /// Null for the only time (one is required).
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          // Same width as the ✕, so HH : MM stays centred.
          const SizedBox(width: AppSpacing.minTouch),
          const Spacer(),
          NumberStepper(
            key: reminderHourKey(index),
            value: hour,
            min: 0,
            max: 23,
            wrap: true,
            pad: true,
            onChanged: (h) => onChanged(h * 60 + minute),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(':', style: AppTextStyles.amountLarge),
          ),
          NumberStepper(
            key: reminderMinuteKey(index),
            value: minute,
            min: 0,
            max: 60 - ReminderSettings.minuteStep,
            step: ReminderSettings.minuteStep,
            wrap: true,
            pad: true,
            onChanged: (m) => onChanged(hour * 60 + m),
          ),
          const Spacer(),
          SizedBox(
            width: AppSpacing.minTouch,
            child: onRemove == null
                ? null
                : IconButton(
                    tooltip: context.l10n.reminderRemoveTime,
                    onPressed: onRemove,
                    icon: const Icon(Icons.close),
                    color: AppColors.textSecondary,
                  ),
          ),
        ],
      ),
    );
  }
}
