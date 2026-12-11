import 'text_utils.dart';

/// Known Turkish chains: the words that name them on a receipt or in an
/// expense title, and their official website (used to fetch the logo).
///
/// Domains were checked by opening each site (e.g. ŞOK's own site is
/// sokmarket.com.tr; File belongs to BİM) and against Brandfetch, which has
/// an icon for each. Aliases are already normalized (see [_normalize]).
/// Order matters: the first match wins, so Macrocenter comes before Migros.
const List<({List<String> aliases, String domain})> _chains = [
  (aliases: ['macrocenter', 'macro center'], domain: 'macrocenter.com.tr'),
  (aliases: ['migros'], domain: 'migros.com.tr'),
  (aliases: ['bim'], domain: 'bim.com.tr'),
  (aliases: ['sok'], domain: 'sokmarket.com.tr'),
  (aliases: ['a101'], domain: 'a101.com.tr'),
  (
    aliases: ['carrefoursa', 'carrefour sa', 'carrefour'],
    domain: 'carrefoursa.com',
  ),
  (aliases: ['file'], domain: 'file.com.tr'),
  (aliases: ['metro'], domain: 'metro-tr.com'),
  (aliases: ['getir'], domain: 'getir.com'),
  (aliases: ['bizim toptan'], domain: 'bizimtoptan.com.tr'),
  (aliases: ['tarim kredi', 'koop market'], domain: 'tkkoop.com.tr'),
  (aliases: ['mopas'], domain: 'mopas.com.tr'),
  (aliases: ['happy center'], domain: 'happycenter.com.tr'),
  (aliases: ['gratis'], domain: 'gratis.com'),
  (aliases: ['rossmann'], domain: 'rossmann.com.tr'),
];

/// The website of the chain named by [merchant] (receipt merchant or expense
/// title) or, failing that, by the whole [badge]; null for unknown shops.
///
/// Matching is Turkish-aware and case-insensitive, and also accepts the
/// dotless spellings receipts often print ("SOK", "BIM"). It works on whole
/// words, so "Bimbo Cafe" is not BİM and "Fileto Restoran" is not File.
String? merchantDomain(String? merchant, String? badge) {
  for (final text in [merchant, badge]) {
    if (text == null) continue;
    final words = ' ${_normalize(text)} ';
    if (words.trim().isEmpty) continue;
    for (final chain in _chains) {
      if (chain.aliases.any((alias) => words.contains(' $alias '))) {
        return chain.domain;
      }
    }
  }
  return null;
}

/// Lowercase (Turkish rules), Turkish letters folded to ASCII, and anything
/// that is not a letter or digit turned into a single space:
/// "ŞOK MARKETLER TİC. A.Ş." → "sok marketler tic a s".
String _normalize(String s) {
  const fold = {'ş': 's', 'ı': 'i', 'ö': 'o', 'ü': 'u', 'ç': 'c', 'ğ': 'g'};
  final lower = trLower(s).split('').map((c) => fold[c] ?? c).join();
  return lower.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}
