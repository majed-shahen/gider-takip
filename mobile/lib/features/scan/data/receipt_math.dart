import '../../../core/models/expense_category.dart';
import '../../../core/utils/money_format.dart';
import '../../groups/data/equal_split.dart';
import 'scanned_receipt.dart';
import '../../../core/l10n/l10n.dart';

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
      ? currentL10n.receiptItemsTotalDiscounted(
          formatKurus(check.readTotalKurus),
        )
      : currentL10n.receiptItemsTotal(formatKurus(check.readTotalKurus));
  return currentL10n.receiptMismatch(
    read,
    formatKurus(check.printedTotalKurus),
    formatKurus(check.differenceKurus.abs()),
  );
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

/// How save_receipt (0011) splits [discountKurus] between the Ben side
/// ([mineTotal]) and the Ortak side ([sharedTotal]): in proportion to the two
/// totals, each rounded down, and the leftover kuruş to the larger side (Ben
/// on a tie). A discount larger than the items is capped at their total.
({int mine, int shared}) splitDiscount(
  int mineTotal,
  int sharedTotal,
  int discountKurus,
) {
  assert(discountKurus >= 0);
  final total = mineTotal + sharedTotal;
  if (total == 0 || discountKurus == 0) return (mine: 0, shared: 0);
  final discount = discountKurus > total ? total : discountKurus;
  final mine = discount * mineTotal ~/ total;
  final shared = discount * sharedTotal ~/ total;
  return mineTotal >= sharedTotal
      ? (mine: discount - shared, shared: shared)
      : (mine: mine, shared: discount - mine);
}

/// Decision 2: the Ben items become a personal expense and the Ortak items
/// a group expense, each after its side's part of the receipt discount
/// ([splitDiscount]). The same numbers save_receipt (0011) saves.
ReceiptSplit splitReceipt(List<ScannedItem> items, {int discountKurus = 0}) {
  int totalOf(bool shared) => items
      .where((i) => i.shared == shared)
      .fold(0, (sum, i) => sum + i.totalKurus);
  final mineTotal = totalOf(false);
  final sharedTotal = totalOf(true);
  final discount = splitDiscount(mineTotal, sharedTotal, discountKurus);

  ReceiptPart? part(bool shared) {
    final amount = shared
        ? sharedTotal - discount.shared
        : mineTotal - discount.mine;
    var count = 0;
    ScannedItem? top;
    for (final item in items) {
      if (item.shared != shared) continue;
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

/// Task 38: the per-member shares of the group expense of a receipt with
/// "Kişi…" items, the same numbers save_receipt (0019) saves:
///
/// 1. The group amount is [ReceiptSplit.sharedKurus] (the 0011 discount
///    rule between Ben and the group, unchanged).
/// 2. Each shared item of a kuruş for n people ([ScannedItem.sharedWith],
///    or every one of [memberIds] for an "Ortak" item): each gets a ~/ n,
///    the leftover a % n goes to [payerId]. Summed per member = their side.
/// 3. share = group amount × side ~/ shared item total; the leftover kuruş
///    go to [payerId].
///
/// Every one of [memberIds] is in the result (0 when on no item). Empty when
/// there is no group part.
Map<String, int> customReceiptShares(
  List<ScannedItem> items, {
  required int discountKurus,
  required String payerId,
  required List<String> memberIds,
}) {
  final groupKurus = splitReceipt(
    items,
    discountKurus: discountKurus,
  ).sharedKurus;
  if (groupKurus == 0) return {};
  final sides = <String, int>{for (final id in memberIds) id: 0};
  void add(String id, int kurus) => sides[id] = (sides[id] ?? 0) + kurus;
  var sharedTotal = 0;
  for (final item in items) {
    if (!item.shared) continue;
    final people = item.sharedWith ?? memberIds;
    final a = item.totalKurus;
    sharedTotal += a;
    for (final id in people) {
      add(id, a ~/ people.length);
    }
    add(payerId, a % people.length);
  }
  final shares = <String, int>{
    for (final e in sides.entries) e.key: groupKurus * e.value ~/ sharedTotal,
  };
  final given = shares.values.fold(0, (a, b) => a + b);
  shares[payerId] = (shares[payerId] ?? 0) + groupKurus - given;
  return shares;
}

/// What each member pays for this receipt, in [memberIds] order: the
/// payer ([payerId]) the Ben part plus their share of the group part, the
/// others their share (0 when on no item). The same numbers save_receipt
/// saves: an equal split (0011, leftover to the payer) or, with "Kişi…"
/// items, [customReceiptShares] (0019). Adds up to what the receipt costs.
Map<String, int> receiptPersonTotals(
  List<ScannedItem> items, {
  required int discountKurus,
  required String payerId,
  required List<String> memberIds,
}) {
  final split = splitReceipt(items, discountKurus: discountKurus);
  final totals = {for (final id in memberIds) id: 0};
  void add(String id, int kurus) => totals[id] = (totals[id] ?? 0) + kurus;
  if (split.sharedKurus > 0 && memberIds.isNotEmpty) {
    if (items.any((i) => i.sharedWith != null)) {
      customReceiptShares(
        items,
        discountKurus: discountKurus,
        payerId: payerId,
        memberIds: memberIds,
      ).forEach(add);
    } else {
      final equal = equalSplit(split.sharedKurus, memberIds.length);
      for (final id in memberIds) {
        add(id, id == payerId ? equal.payer : equal.each);
      }
    }
  }
  add(payerId, split.mineKurus);
  return totals;
}

/// Task 44: the items as save_receipt (0023) counts them when another
/// member ([payerId]) paid: a "Ben" item is the payer's own, shared with
/// only them. Pass the result to [receiptPersonTotals] with that payer.
List<ScannedItem> itemsForPayer(List<ScannedItem> items, String payerId) => [
  for (final item in items)
    item.shared ? item : item.withShared(true, people: [payerId]),
];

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
      // "Kişi…" only (0019); without it the item is Ben or Ortak as before.
      'shared_with': ?item.sharedWith,
    },
];
