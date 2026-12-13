import '../../notifications/data/reminder_settings.dart';

/// The user's row in public.profiles (only the fields the app uses so far).
class Profile {
  const Profile({
    required this.displayName,
    required this.monthlyIncomeKurus,
    this.bankReadingEnabled = false,
    this.billRemindersEnabled = true,
    this.reminderSettings = ReminderSettings.defaults,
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

  Profile copyWith({
    String? displayName,
    int? monthlyIncomeKurus,
    bool? bankReadingEnabled,
    bool? billRemindersEnabled,
    ReminderSettings? reminderSettings,
  }) => Profile(
    displayName: displayName ?? this.displayName,
    monthlyIncomeKurus: monthlyIncomeKurus ?? this.monthlyIncomeKurus,
    bankReadingEnabled: bankReadingEnabled ?? this.bankReadingEnabled,
    billRemindersEnabled: billRemindersEnabled ?? this.billRemindersEnabled,
    reminderSettings: reminderSettings ?? this.reminderSettings,
  );
}
