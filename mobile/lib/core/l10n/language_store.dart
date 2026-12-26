import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// The chosen language on the phone (task 51), so the app starts in it
/// before the profile loads, and the bank-SMS background isolate (no
/// session) knows it. The profile keeps the same value for the server.
abstract class LanguageStore {
  Future<AppLanguage?> read();
  Future<void> save(AppLanguage language);
}

class PrefsLanguageStore implements LanguageStore {
  const PrefsLanguageStore();

  static const _key = 'app_language';

  @override
  Future<AppLanguage?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppLanguage.fromCode(prefs.getString(_key));
    } catch (_) {
      // Unreadable: fall back to the phone's language.
      return null;
    }
  }

  @override
  Future<void> save(AppLanguage language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, language.code);
  }
}
