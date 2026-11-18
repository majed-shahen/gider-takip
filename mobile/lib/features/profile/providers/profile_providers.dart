import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/providers/auth_provider.dart';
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

/// "Banka mesajlarını oku". State only; reading SMS / notifications and the
/// Android permission come in the bank phase. Off until then. Still in
/// memory (profiles.bank_reading_enabled is used in a later step).
class BankReadingNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(userSessionProvider);
    return false;
  }

  void set(bool enabled) => state = enabled;
}

final bankReadingEnabledProvider = NotifierProvider<BankReadingNotifier, bool>(
  BankReadingNotifier.new,
);
