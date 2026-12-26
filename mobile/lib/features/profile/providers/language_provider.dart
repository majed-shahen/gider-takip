import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/language_store.dart';
import 'profile_providers.dart';

/// Where the chosen language is kept on the phone. Tests override it.
final languageStoreProvider = Provider<LanguageStore>(
  (_) => const PrefsLanguageStore(),
);

/// The language saved on this phone, read in main() before the first frame
/// (null: never chosen). Tests leave it null.
final savedLanguageProvider = Provider<AppLanguage?>((_) => null);

/// The phone's own language as an app language. Tests fix it to Turkish.
final phoneLanguageProvider = Provider<AppLanguage>(
  (_) => languageForPhone(PlatformDispatcher.instance.locale),
);

/// The language the app is shown in (task 51): see [resolveLanguage].
/// Also keeps the global [appLanguage] (formatters, error messages) and
/// the phone's copy in step with it.
class AppLanguageNotifier extends Notifier<AppLanguage> {
  /// The phone's value: what main() read, then every choice / profile value.
  AppLanguage? _saved;
  bool _savedRead = false;

  @override
  AppLanguage build() {
    if (!_savedRead) {
      _saved = ref.read(savedLanguageProvider);
      _savedRead = true;
    }
    final fromProfile = ref.watch(
      profileProvider.select((p) => p.value?.language),
    );
    // The profile wins (chosen maybe on another phone): keep a copy here.
    if (fromProfile != null && fromProfile != _saved) {
      _saved = fromProfile;
      ref.read(languageStoreProvider).save(fromProfile).ignore();
    }
    final language = resolveLanguage(
      profile: fromProfile,
      saved: _saved,
      phone: ref.read(phoneLanguageProvider),
    );
    appLanguage = language;
    return language;
  }

  /// "Dil" in Profil: switches at once and keeps it on the phone, then saves
  /// it on the profile. Returns false if the profile couldn't be saved (the
  /// phone keeps the choice; the caller shows the error).
  Future<bool> choose(AppLanguage language) async {
    _saved = language;
    appLanguage = language;
    state = language;
    try {
      await ref.read(languageStoreProvider).save(language);
    } catch (_) {
      // Not kept on the phone: the profile still has it after sign-in.
    }
    // Signed out (no profile): only the phone keeps it.
    if (ref.read(profileProvider).value == null) return true;
    return ref.read(profileProvider.notifier).setLanguage(language);
  }
}

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, AppLanguage>(
  AppLanguageNotifier.new,
);
