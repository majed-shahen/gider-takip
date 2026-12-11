import '../../../core/models/expense_category.dart';
import '../../../core/utils/money_format.dart';
import 'scanned_receipt.dart';

/// Do the items add up to the printed "TOPLAM"?
///
/// read total = sum of the item lines − the receipt-wide discount.
class ReceiptCheck {
  const ReceiptCheck({
    required this.itemsKurus,
    required this.discountKurus,
    required this.printedTotalKurus,
  });

  final int itemsKurus;
  final int discountKurus;
  final int printedTotalKurus;

  int get readTotalKurus => itemsKurus - discountKurus;

  /// Positive: the items are short of the printed total (an item is
  /// missing or read too low). Negative: they are over it.
  int get differenceKurus => printedTotalKurus - readTotalKurus;

  bool get matches => differenceKurus == 0;
}

ReceiptCheck checkReceipt(
  List<ScannedItem> items, {
  required int discountKurus,
  required int printedTotalKurus,
}) => ReceiptCheck(
  itemsKurus: items.fold(0, (sum, i) => sum + i.totalKurus),
  discountKurus: discountKurus,
  printedTotalKurus: printedTotalKurus,
);

/// The banner text on Tarama Sonucu, or null when the totals match.
String? receiptMismatchMessage(ReceiptCheck check) {
  if (check.matches) return null;
  final read = check.discountKurus > 0
      ? 'Ürünlerin toplamı (indirimle) ${formatKurus(check.readTotalKurus)}'
      : 'Ürünlerin toplamı ${formatKurus(check.readTotalKurus)}';
  return '$read, fişteki toplam ${formatKurus(check.printedTotalKurus)}. '
      '${formatKurus(check.differenceKurus.abs())} fark var. Eksik ya da '
      'yanlış okunan ürünü düzelt.';
}

/// Splits [discountKurus] over [amounts] in proportion to each amount, in
/// whole kuruş, so the parts add up to the discount exactly.
///
/// Largest remainder method: everyone gets the rounded-down share, then the
/// leftover kuruş go one by one to the largest remainders (ties: earlier
/// item first). A discount larger than the total is capped at the total.
List<int> allocateDiscount(List<int> amounts, int discountKurus) {
  assert(discountKurus >= 0);
  final total = amounts.fold(0, (sum, a) => sum + a);
  if (total == 0 || discountKurus == 0) return [for (final _ in amounts) 0];
  final discount = discountKurus > total ? total : discountKurus;

  final shares = [for (final a in amounts) a * discount ~/ total];
  final remainders = [
    for (final (i, a) in amounts.indexed) (i, a * discount % total),
  ]..sort((x, y) => y.$2 != x.$2 ? y.$2.compareTo(x.$2) : x.$1.compareTo(y.$1));

  var leftover = discount - shares.fold(0, (sum, s) => sum + s);
  for (final (i, _) in remainders) {
    if (leftover == 0) break;
    shares[i]++;
    leftover--;
  }
  return shares;
}

/// The "Ben" or "Ortak" part of a receipt: what becomes one expense.
class ReceiptPart {
  const ReceiptPart({
    required this.amountKurus,
    required this.category,
    required this.itemCount,
  });

  /// After this part's share of the receipt-wide discount.
  final int amountKurus;

  /// The category of the most expensive item in this part (database.md:
  /// used for the expense's icon; category totals use the items).
  final ExpenseCategory category;

  final int itemCount;
}

/// Decision 2: a receipt becomes a personal expense (Ben items) and a group
/// expense (Ortak items). A part that would be ₺0 is null (not saved).
class ReceiptSplit {
  const ReceiptSplit({this.mine, this.shared});

  final ReceiptPart? mine;
  final ReceiptPart? shared;

  int get mineKurus => mine?.amountKurus ?? 0;
  int get sharedKurus => shared?.amountKurus ?? 0;
}

ReceiptSplit splitReceipt(List<ScannedItem> items, {int discountKurus = 0}) {
  final discounts = allocateDiscount([
    for (final i in items) i.totalKurus,
  ], discountKurus);

  ReceiptPart? part(bool shared) {
    var amount = 0;
    var count = 0;
    ScannedItem? top;
    for (final (index, item) in items.indexed) {
      if (item.shared != shared) continue;
      amount += item.totalKurus - discounts[index];
      count++;
      // Strictly greater: on a tie the earlier item wins.
      if (top == null || item.totalKurus > top.totalKurus) top = item;
    }
    if (amount <= 0 || top == null) return null;
    return ReceiptPart(
      amountKurus: amount,
      category: top.category,
      itemCount: count,
    );
  }

  return ReceiptSplit(mine: part(false), shared: part(true));
}

/// The items as `save_receipt` (0010) expects them in its `p_items` jsonb.
List<Map<String, Object?>> receiptItemRows(List<ScannedItem> items) => [
  for (final (i, item) in items.indexed)
    {
      'position': i + 1,
      'name': item.name,
      'normalized_name': normalizeItemName(item.name),
      'quantity': item.quantity,
      'total_kurus': item.totalKurus,
      'category_key': item.category.key,
      'is_shared': item.shared,
    },
];
