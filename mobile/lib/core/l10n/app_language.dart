import 'dart:ui' show Locale;

/// The app's languages (task 51). Turkish is the main one; Arabic may come
/// later, so code never assumes there are only two.
enum AppLanguage {
  tr,
  en;

  Locale get locale => Locale(name);

  /// The value stored in profiles.language and on the phone.
  String get code => name;

  /// 'tr' / 'en'; null for anything else (an old row, a missing value).
  static AppLanguage? fromCode(String? code) => values.asNameMap()[code];
}

/// The language the app is shown in right now. Set only by
/// appLanguageProvider (features/profile/providers/language_provider.dart);
/// read by code that has no BuildContext: the money and date formatters,
/// error messages, notification texts. Turkish until the provider runs, so
/// unit tests are Turkish by default.
AppLanguage appLanguage = AppLanguage.tr;

/// The first language, before the user chose one: English on a phone set to
/// English, otherwise Turkish.
AppLanguage languageForPhone(Locale phoneLocale) =>
    phoneLocale.languageCode == 'en' ? AppLanguage.en : AppLanguage.tr;

/// Which language to show: the profile's (the user chose it, maybe on
/// another phone), else the one saved on this phone, else [phone]'s.
AppLanguage resolveLanguage({
  AppLanguage? profile,
  AppLanguage? saved,
  required AppLanguage phone,
}) => profile ?? saved ?? phone;
