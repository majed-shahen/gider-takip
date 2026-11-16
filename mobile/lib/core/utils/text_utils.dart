/// Lowercases [s] with Turkish rules: "I" → "ı" and "İ" → "i".
///
/// Dart's toLowerCase() turns "I" into "i" and "İ" into "i̇" (i + combining
/// dot), so a plain search for "bim" would not find "BİM".
String trLower(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

/// Uppercases [s] with Turkish rules: "i" → "İ" and "ı" → "I".
/// (Dart's toUpperCase() turns "i" into "I".)
String trUpper(String s) =>
    s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
