import '../l10n/app_language.dart';

// Month names per language (task 51). Dates read "16 Kasım 2026" /
// "16 November 2026": the same order in both languages.
const _months = {
  AppLanguage.tr: [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ],
  AppLanguage.en: [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ],
};

/// "Kasım" / "November", in [language] (default: the app's language).
String monthName(DateTime date, {AppLanguage? language}) =>
    _months[language ?? appLanguage]![date.month - 1];

/// "16 Kasım 2026"
String formatDate(DateTime date) =>
    '${date.day} ${monthName(date)} ${date.year}';

/// "12 Kasım"
String formatDayMonth(DateTime date) => '${date.day} ${monthName(date)}';

/// "Kasım 2026"
String formatMonth(DateTime date) => '${monthName(date)} ${date.year}';
