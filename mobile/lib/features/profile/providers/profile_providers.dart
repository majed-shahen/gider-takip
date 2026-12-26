import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/app_language.dart';

import '../../auth/providers/auth_provider.dart';
import '../../groups/providers/groups_providers.dart';
import '../../notifications/data/reminder_settings.dart';
import '../data/data_reset_repository.dart';
import '../data/profile.dart';
import '../data/profile_repository.dart';

/// Where the profile is stored. Tests override this with a fake.
final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(Supabase.instance.client),
);

/// The signed-in user's profile (name, income) from public.profiles.
/// Null when signed out. Loads again for every sign-in session.
class ProfileNotifier extends AsyncNotifier<Profile?> {
  ProfileRepository get _repo => ref.read(profileRepositoryProvider);

  @override
  Future<Profile?> build() async {
    final session = ref.watch(userSessionProvider);
    if (session == null) return null;
    return _repo.fetch(session.$1);
  }

  /// Saves the name. Returns false if it couldn't be saved (no network...);
  /// then nothing changes.
  Future<bool> updateDisplayName(String name) => _update(
    (repo, userId) => repo.updateDisplayName(userId, name.trim()),
    (profile) => profile.copyWith(displayName: name.trim()),
  );

  /// Saves the monthly income (kuruş). Returns false if it failed.
  Future<bool> updateMonthlyIncome(int kurus) {
    assert(kurus > 0);
    return _update(
      (repo, userId) => repo.updateMonthlyIncome(userId, kurus),
      (profile) => profile.copyWith(monthlyIncomeKurus: kurus),
    );
  }

  /// "Banka mesajlarını oku". Returns false if it couldn't be saved.
  Future<bool> setBankReading(bool enabled) => _update(
    (repo, userId) => repo.updateBankReading(userId, enabled),
    (profile) => profile.copyWith(bankReadingEnabled: enabled),
  );

  /// "Son ödeme günü hatırlat". Returns false if it couldn't be saved.
  Future<bool> setBillReminders(bool enabled) => _update(
    (repo, userId) => repo.updateBillReminders(userId, enabled),
    (profile) => profile.copyWith(billRemindersEnabled: enabled),
  );

  /// "Hatırlatma ayarları" (task 40), saved sorted. Returns false if it
  /// couldn't be saved.
  Future<bool> setReminderSettings(ReminderSettings settings) {
    assert(settings.isValid);
    final sorted = settings.sorted();
    return _update(
      (repo, userId) => repo.updateReminderSettings(userId, sorted),
      (profile) => profile.copyWith(reminderSettings: sorted),
    );
  }

  /// The app language (task 51). Returns false if it couldn't be saved.
  Future<bool> setLanguage(AppLanguage language) => _update(
    (repo, userId) => repo.updateLanguage(userId, language),
    (profile) => profile.copyWith(language: language),
  );

  /// Bildirimler was opened: [seenAt] is the server's time of it (task 45).
  void setNotificationsSeenAt(DateTime seenAt) {
    final profile = state.value;
    if (profile != null) {
      state = AsyncData(profile.copyWith(notificationsSeenAt: seenAt));
    }
  }

  /// Writes first, then updates the state, so the screen never shows a
  /// value that isn't saved.
  Future<bool> _update(
    Future<void> Function(ProfileRepository repo, String userId) write,
    Profile Function(Profile profile) change,
  ) async {
    final userId = ref.read(authProvider)?.id;
    final profile = state.value;
    if (userId == null || profile == null) return false;
    try {
      await write(_repo, userId);
    } catch (_) {
      return false;
    }
    state = AsyncData(change(profile));
    return true;
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, Profile?>(
  ProfileNotifier.new,
);

/// The name shown on Home and Profil ('' while loading).
final displayNameProvider = Provider<String>(
  (ref) => ref.watch(profileProvider).value?.displayName ?? '',
);

/// Monthly income (maaş) in kuruş, 0 while loading. New accounts start at 0
/// (the database default) until the user enters it on Profil.
final monthlyIncomeProvider = Provider<int>(
  (ref) => ref.watch(profileProvider).value?.monthlyIncomeKurus ?? 0,
);

/// "Banka mesajlarını oku" (profiles.bank_reading_enabled). Saved state
/// only; reading SMS / notifications and the Android permission come in the
/// bank phase. Off while loading (the database default). Change it with
/// [ProfileNotifier.setBankReading].
final bankReadingEnabledProvider = Provider<bool>(
  (ref) => ref.watch(profileProvider).value?.bankReadingEnabled ?? false,
);

/// "Son ödeme günü hatırlat" (profiles.bill_reminders_enabled). Saved state
/// only; notifications come later. On while loading (the database default).
/// Change it with [ProfileNotifier.setBillReminders].
final billRemindersProvider = Provider<bool>(
  (ref) => ref.watch(profileProvider).value?.billRemindersEnabled ?? true,
);

/// When bill reminders arrive (task 40). The defaults while loading.
final reminderSettingsProvider = Provider<ReminderSettings>(
  (ref) =>
      ref.watch(profileProvider).value?.reminderSettings ??
      ReminderSettings.defaults,
);

/// The reset functions (migration 0014). Tests override this with a fake.
final dataResetRepositoryProvider = Provider<DataResetRepository>(
  (ref) => SupabaseDataResetRepository(Supabase.instance.client),
);

/// "Harcamalarımı sıfırla" ([everything] false) or "Her şeyi sıfırla"
/// (true), then every screen loads its data again (empty states).
///
/// "Her şeyi sıfırla" is refused here already, with [SettleBeforeReset],
/// while my balance in a loaded group isn't 0 (the first group by name, like
/// the database, which refuses it too).
Future<void> resetMyData(WidgetRef ref, {required bool everything}) async {
  if (everything) checkCanResetEverything(ref);
  final repo = ref.read(dataResetRepositoryProvider);
  if (everything) {
    await repo.resetEverything();
  } else {
    await repo.resetPersonalData();
  }
  ref.read(authProvider.notifier).reloadData();
}

/// Throws [SettleBeforeReset] if my balance in a loaded group isn't 0.
void checkCanResetEverything(WidgetRef ref) {
  final me = ref.read(authProvider)?.id;
  if (me == null) return;
  final groups = [...?ref.read(myGroupsProvider).value]
    ..sort((a, b) => a.group.name.compareTo(b.group.name));
  for (final g in groups) {
    if (g.netOf(me) != 0) throw SettleBeforeReset(g.group.name);
  }
}
