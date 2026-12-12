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

/// A number with its Turkish possessive suffix: "1'i", "6'sı", "20'si",
/// "86'sı", "90'ı", "100'ü". With [accusative]: "86'sını", "80'ini", "3'ünü".
///
/// Turkish picks the suffix from the last spoken number word:
/// bir/beş/sekiz → 'i, iki/yedi → 'si, üç/dört → 'ü, altı → 'sı,
/// dokuz → 'u, on/otuz → 'u, yirmi/elli → 'si, kırk/altmış/doksan → 'ı,
/// yetmiş/seksen → 'i, yüz → 'ü, bin → 'i.
String trNumberSuffix(int n, {bool accusative = false}) {
  const ones = {
    1: "'i",
    2: "'si",
    3: "'ü",
    4: "'ü",
    5: "'i",
    6: "'sı",
    7: "'si",
    8: "'i",
    9: "'u",
  };
  const tens = {
    1: "'u",
    2: "'si",
    3: "'u",
    4: "'ı",
    5: "'si",
    6: "'ı",
    7: "'i",
    8: "'i",
    9: "'ı",
  };

  final abs = n.abs();
  final String suffix;
  if (abs == 0) {
    suffix = "'ı"; // sıfır
  } else if (abs % 10 != 0) {
    suffix = ones[abs % 10]!;
  } else if (abs % 100 != 0) {
    suffix = tens[(abs ~/ 10) % 10]!;
  } else if (abs % 1000 != 0) {
    suffix = "'ü"; // yüz
  } else {
    suffix = "'i"; // bin
  }

  // Accusative adds "n" + the suffix's own vowel: 'sı → 'sını, 'ü → 'ünü.
  final withCase = accusative
      ? '${suffix}n${suffix[suffix.length - 1]}'
      : suffix;
  return '$n$withCase';
}

/// Lowercase without Turkish letters, for matching messages written either
/// way: "Harcamanız" and "HARCAMANIZ" and "harcamaniz" → "harcamaniz".
/// Each character maps to exactly one character, so a match's positions
/// are the same in the original text.
String trFold(String s) {
  const map = {'ı': 'i', 'ş': 's', 'ğ': 'g', 'ü': 'u', 'ö': 'o', 'ç': 'c'};
  final lower = trLower(s);
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    out.write(map[char] ?? char);
  }
  return out.toString();
}

/// "KENT KART ISLETME" → "Kent Kart Isletme"; "ŞOK MARKET" → "Şok Market".
String trTitleCase(String s) => s
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => trUpper(w.substring(0, 1)) + trLower(w.substring(1)))
    .join(' ');
