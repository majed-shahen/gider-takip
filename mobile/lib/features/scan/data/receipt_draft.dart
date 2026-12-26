import '../../../core/utils/text_utils.dart';
import 'receipt_math.dart';
import 'scanned_receipt.dart';
import '../../../core/l10n/l10n.dart';

/// The receipt as the user is reviewing it on Tarama Sonucu ("Fişi kontrol
/// et"). Immutable: every edit returns a new draft with [edited] set.
class ReceiptDraft {
  const ReceiptDraft({
    required this.merchant,
    required this.badge,
    required this.purchasedAt,
    required this.items,
    required this.printedTotalKurus,
    required this.discountKurus,
    required this.totalMissing,
    this.yearCorrected = false,
    this.model,
    this.edited = false,
  });

  factory ReceiptDraft.fromScan(ScannedReceipt receipt) => ReceiptDraft(
    merchant: receipt.merchant,
    badge: receipt.badge ?? badgeFor(receipt.merchant),
    purchasedAt: receipt.purchasedAt,
    items: receipt.items,
    printedTotalKurus: receipt.totalKurus,
    discountKurus: receipt.discountKurus,
    totalMissing: receipt.warnings.contains(ScanWarning.totalMissing),
    yearCorrected: receipt.warnings.contains(ScanWarning.yearCorrected),
    model: receipt.model,
  );

  final String merchant;

  /// Icon-tile text, e.g. "ŞOK".
  final String? badge;

  /// Null: the receipt shows no date; the save time is used.
  final DateTime? purchasedAt;

  final List<ScannedItem> items;

  /// "TOPLAM" as printed (0 when [totalMissing]).
  final int printedTotalKurus;

  /// Discount on the whole receipt.
  final int discountKurus;

  /// No readable "TOPLAM": nothing to compare the items with.
  final bool totalMissing;

  /// The server changed the read year to this year: shown as a small
  /// "Yıl düzeltildi" note until the user picks a date.
  final bool yearCorrected;

  final String? model;

  /// The user changed something (closing then asks for confirmation).
  final bool edited;

  bool get dateMissing => purchasedAt == null;

  ReceiptDraft _copy({
    String? merchant,
    String? badge,
    DateTime? purchasedAt,
    List<ScannedItem>? items,
    bool? yearCorrected,
  }) => ReceiptDraft(
    merchant: merchant ?? this.merchant,
    badge: badge ?? this.badge,
    purchasedAt: purchasedAt ?? this.purchasedAt,
    items: items ?? this.items,
    printedTotalKurus: printedTotalKurus,
    discountKurus: discountKurus,
    totalMissing: totalMissing,
    yearCorrected: yearCorrected ?? this.yearCorrected,
    model: model,
    edited: true,
  );

  /// [item] replaces item [index]. Use ScannedItem.copyWith, which also
  /// clears the item's warning (the user has checked it).
  ReceiptDraft updateItem(int index, ScannedItem item) =>
      _copy(items: [...items]..[index] = item);

  /// Item [index] becomes "Ortak" ([shared]) or "Ben".
  ReceiptDraft setShared(int index, bool shared) =>
      _copy(items: [...items]..[index] = items[index].withShared(shared));

  /// Item [index] becomes "Kişi…": shared with [people] (user ids).
  ReceiptDraft setPeople(int index, List<String> people) => _copy(
    items: [...items]..[index] = items[index].withShared(true, people: people),
  );

  /// Every "Kişi…" item back to "Ortak" (another group was picked: the
  /// people of the old one aren't in it).
  ReceiptDraft clearPeople() => hasPeople
      ? _copy(
          items: [
            for (final i in items)
              i.sharedWith == null ? i : i.withShared(true),
          ],
        )
      : this;

  /// Task 44: another member paid: every item starts as "Ortak" (also
  /// drops "Kişi…" people picked in another group).
  ReceiptDraft allShared() =>
      _copy(items: [for (final i in items) i.withShared(true)]);

  ReceiptDraft removeItem(int index) =>
      _copy(items: [...items]..removeAt(index));

  ReceiptDraft addItem(ScannedItem item) => _copy(items: [...items, item]);

  /// A new shop name; the badge follows it.
  ReceiptDraft withMerchant(String name) {
    final trimmed = name.trim();
    return _copy(merchant: trimmed, badge: badgeFor(trimmed) ?? '');
  }

  ReceiptDraft withDate(DateTime date) =>
      _copy(purchasedAt: date, yearCorrected: false);

  /// Sum of the items − discount vs. the printed total.
  ReceiptCheck get check => checkReceipt(
    items,
    discountKurus: discountKurus,
    printedTotalKurus: printedTotalKurus,
  );

  /// The live mismatch banner, or null when the totals match (or there is
  /// no printed total to compare with).
  String? get mismatchMessage =>
      totalMissing ? null : receiptMismatchMessage(check);

  /// Some items are "Ortak": saving needs a group.
  bool get hasShared => items.any((i) => i.shared);

  /// Some items are "Kişi…": the group expense gets per-member shares.
  bool get hasPeople => items.any((i) => i.sharedWith != null);

  /// "Benim payım" / "Ortak".
  ReceiptSplit get split => splitReceipt(items, discountKurus: discountKurus);

  /// What the expense will be: items − discount (never below 0).
  int get paidKurus {
    final read = check.readTotalKurus;
    return read < 0 ? 0 : read;
  }

  /// Why Kaydet can't save yet, or null. A total mismatch is only a warning:
  /// the user may know better than the paper.
  String? get blockReason {
    if (merchant.trim().isEmpty) return currentL10n.receiptNeedMerchant;
    if (items.isEmpty) return currentL10n.receiptNeedItem;
    if (items.any((i) => i.totalKurus == 0)) {
      return currentL10n.receiptFixUnpriced;
    }
    if (paidKurus == 0) return currentL10n.receiptZeroTotal;
    return null;
  }

  /// The reviewed receipt, as ReceiptRepository.save sends it.
  ScannedReceipt toReceipt() => ScannedReceipt(
    status: ScanStatus.ok,
    merchant: merchant.trim(),
    badge: (badge?.isEmpty ?? true) ? null : badge,
    purchasedAt: purchasedAt,
    // 0 = not printed: save_receipt then stores the items total.
    totalKurus: totalMissing ? 0 : printedTotalKurus,
    discountKurus: discountKurus,
    items: items,
    model: model,
  );
}

/// Icon-tile text from a shop name: the first word's letters and digits,
/// at most 4, Turkish uppercase ("migros jet" → "MİGR", "a101" → "A101").
/// Same rule as the scan-receipt function. Null when nothing is left.
String? badgeFor(String merchant) {
  final words = merchant.trim().split(RegExp(r'\s+'));
  final letters = words.first
      .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '')
      .characters4;
  return letters.isEmpty ? null : trUpper(letters);
}

extension on String {
  /// The first 4 characters (by code point, so "Ş" counts as one).
  String get characters4 => String.fromCharCodes(runes.take(4));
}
