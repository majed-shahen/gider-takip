import '../../../core/l10n/app_language.dart';
import '../../notifications/data/reminder_settings.dart';

/// The user's row in public.profiles (only the fields the app uses so far).
class Profile {
  const Profile({
    required this.displayName,
    required this.monthlyIncomeKurus,
    this.bankReadingEnabled = false,
    this.billRemindersEnabled = true,
    this.reminderSettings = ReminderSettings.defaults,
    this.notificationsSeenAt,
    this.language,
  });

  final String displayName;

  /// In kuruş.
  final int monthlyIncomeKurus;

  /// "Banka mesajlarını oku" (profiles.bank_reading_enabled, default off).
  final bool bankReadingEnabled;

  /// "Son ödeme günü hatırlat" (profiles.bill_reminders_enabled, default on).
  final bool billRemindersEnabled;

  /// When bill reminders arrive (profiles.reminder_*, task 40).
  final ReminderSettings reminderSettings;

  /// When Bildirimler was last opened, on any device
  /// (profiles.notifications_seen_at, task 45). Null: never.
  final DateTime? notificationsSeenAt;

  /// The app language the user chose (profiles.language, task 51). Null:
  /// never chosen, the app follows the phone.
  final AppLanguage? language;

  Profile copyWith({
    String? displayName,
    int? monthlyIncomeKurus,
    bool? bankReadingEnabled,
    bool? billRemindersEnabled,
    ReminderSettings? reminderSettings,
    DateTime? notificationsSeenAt,
    AppLanguage? language,
  }) => Profile(
    displayName: displayName ?? this.displayName,
    monthlyIncomeKurus: monthlyIncomeKurus ?? this.monthlyIncomeKurus,
    bankReadingEnabled: bankReadingEnabled ?? this.bankReadingEnabled,
    billRemindersEnabled: billRemindersEnabled ?? this.billRemindersEnabled,
    reminderSettings: reminderSettings ?? this.reminderSettings,
    notificationsSeenAt: notificationsSeenAt ?? this.notificationsSeenAt,
    language: language ?? this.language,
  );
}
