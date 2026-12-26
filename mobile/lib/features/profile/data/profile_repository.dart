import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/utils/debug_log.dart';
import '../../notifications/data/reminder_settings.dart';
import 'profile.dart';

/// Reads and writes the signed-in user's profile. The app uses
/// [SupabaseProfileRepository]; tests use a fake. Methods throw on error
/// (no network, ...).
abstract class ProfileRepository {
  Future<Profile> fetch(String userId);

  Future<void> updateDisplayName(String userId, String displayName);

  Future<void> updateMonthlyIncome(String userId, int kurus);

  Future<void> updateBankReading(String userId, bool enabled);

  Future<void> updateBillReminders(String userId, bool enabled);

  /// Saves [settings] (already valid; the database checks them again).
  Future<void> updateReminderSettings(String userId, ReminderSettings settings);

  /// The app language (task 51).
  Future<void> updateLanguage(String userId, AppLanguage language);
}

/// public.profiles via PostgREST. RLS (0004_rls.sql) lets a user read and
/// update only their own row, so [userId] can't reach anyone else's data.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._db);

  final SupabaseClient _db;

  static const _table = 'profiles';

  // logErrors: the original error is printed in debug builds, then rethrown.

  @override
  Future<Profile> fetch(String userId) => logErrors(
    'ProfileRepository.fetch',
    () async {
      final row = await _db
          .from(_table)
          .select(
            'display_name, monthly_income_kurus, '
            'bank_reading_enabled, bill_reminders_enabled, '
            'reminder_days_before, reminder_every_days, reminder_times, '
            'notifications_seen_at, language',
          )
          .eq('id', userId)
          .single();
      return Profile(
        displayName: row['display_name'] as String,
        // bigint arrives as a JSON integer, so it is a Dart int (never double).
        monthlyIncomeKurus: row['monthly_income_kurus'] as int,
        bankReadingEnabled: row['bank_reading_enabled'] as bool,
        billRemindersEnabled: row['bill_reminders_enabled'] as bool,
        reminderSettings: ReminderSettings(
          daysBefore: row['reminder_days_before'] as int,
          everyDays: row['reminder_every_days'] as int,
          times: [for (final t in row['reminder_times'] as List) t as int],
        ),
        notificationsSeenAt: switch (row['notifications_seen_at']) {
          final String at => DateTime.parse(at).toLocal(),
          _ => null,
        },
        language: AppLanguage.fromCode(row['language'] as String?),
      );
    },
  );

  @override
  Future<void> updateDisplayName(String userId, String displayName) =>
      logErrors(
        'ProfileRepository.updateDisplayName',
        () => _db
            .from(_table)
            .update({'display_name': displayName})
            .eq('id', userId),
      );

  @override
  Future<void> updateMonthlyIncome(String userId, int kurus) => logErrors(
    'ProfileRepository.updateMonthlyIncome',
    () => _db
        .from(_table)
        .update({'monthly_income_kurus': kurus})
        .eq('id', userId),
  );

  @override
  Future<void> updateBankReading(String userId, bool enabled) => logErrors(
    'ProfileRepository.updateBankReading',
    () => _db
        .from(_table)
        .update({'bank_reading_enabled': enabled})
        .eq('id', userId),
  );

  @override
  Future<void> updateBillReminders(String userId, bool enabled) => logErrors(
    'ProfileRepository.updateBillReminders',
    () => _db
        .from(_table)
        .update({'bill_reminders_enabled': enabled})
        .eq('id', userId),
  );

  @override
  Future<void> updateReminderSettings(
    String userId,
    ReminderSettings settings,
  ) => logErrors(
    'ProfileRepository.updateReminderSettings',
    () => _db
        .from(_table)
        .update({
          'reminder_days_before': settings.daysBefore,
          'reminder_every_days': settings.everyDays,
          'reminder_times': settings.times,
        })
        .eq('id', userId),
  );

  @override
  Future<void> updateLanguage(String userId, AppLanguage language) => logErrors(
    'ProfileRepository.updateLanguage',
    () => _db.from(_table).update({'language': language.code}).eq('id', userId),
  );
}
