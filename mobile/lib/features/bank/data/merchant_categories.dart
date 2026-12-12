import '../../../core/models/expense_category.dart';
import '../../../core/utils/text_utils.dart';

/// Merchant name keywords (folded: lower case, no Turkish letters) → the
/// suggested category on BankAlert. The user can change it before saving.
const _keywords = <(ExpenseCategory, List<String>)>[
  (
    ExpenseCategory.ulasim,
    [
      'kent kart',
      'kentkart',
      'iett',
      'metro',
      'otobus',
      'bilet',
      'taksi',
      'taxi',
      'marti',
      'bitaksi',
      'petrol',
      'opet',
      'shell',
      'akaryakit',
      'pegasus',
      'thy',
      'turk hava',
    ],
  ),
  (
    ExpenseCategory.market,
    [
      'bim',
      'a101',
      'sok',
      'migros',
      'carrefour',
      'file market',
      'market',
      'getir',
      'bakkal',
      'hakmar',
      'macro',
    ],
  ),
  (
    ExpenseCategory.yemeIcme,
    [
      'cafe',
      'kafe',
      'kahve',
      'coffee',
      'starbucks',
      'restoran',
      'restaurant',
      'burger',
      'pizza',
      'doner',
      'lokanta',
      'yemek',
      'kebap',
      'simit',
    ],
  ),
  (
    ExpenseCategory.eglence,
    [
      'netflix',
      'spotify',
      'youtube',
      'disney',
      'sinema',
      'cinema',
      'steam',
      'playstation',
      'biletix',
      'exxen',
      'blutv',
    ],
  ),
  (
    ExpenseCategory.fatura,
    [
      'turkcell',
      'vodafone',
      'turk telekom',
      'superonline',
      'enerji',
      'elektrik',
      'dogalgaz',
      'igdas',
      'iski',
      'aski',
    ],
  ),
  (
    ExpenseCategory.kisiselBakim,
    ['eczane', 'gratis', 'watsons', 'rossmann', 'kuafor', 'berber'],
  ),
  (ExpenseCategory.temizlik, ['temizlik']),
];

/// The suggested category for a merchant; Diğer when nothing fits. Whole
/// words only, so "BİM" doesn't match inside "BİMEKS".
ExpenseCategory suggestCategory(String merchant) {
  final name = ' ${trFold(merchant).replaceAll(RegExp(r'[^a-z0-9]+'), ' ')} ';
  for (final (category, words) in _keywords) {
    for (final word in words) {
      if (name.contains(' $word ')) return category;
    }
  }
  return ExpenseCategory.diger;
}
