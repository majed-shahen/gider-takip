const _trMonths = [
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
];

/// "16 Kasım 2026"
String formatTrDate(DateTime date) =>
    '${date.day} ${_trMonths[date.month - 1]} ${date.year}';

/// "Kasım"
String trMonthName(DateTime date) => _trMonths[date.month - 1];

/// "Kasım 2026"
String formatTrMonth(DateTime date) =>
    '${_trMonths[date.month - 1]} ${date.year}';
