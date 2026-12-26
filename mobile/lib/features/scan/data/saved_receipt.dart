import '../../../core/models/expense_category.dart';
import 'receipt_math.dart';
import 'scanned_receipt.dart';
import '../../../core/l10n/l10n.dart';

/// A receipt that is already saved (public.receipts + its items), for the
/// receipt detail on Geçmiş. The content is a [ScannedReceipt], so the
/// same math (splitReceipt) and widgets work on it.
class SavedReceipt {
  const SavedReceipt({
    required this.receipt,
    this.imagePath,
    this.groupId,
    this.payerId,
    this.groupShares = const {},
  });

  final ScannedReceipt receipt;

  /// The group of the receipt's group expense, if it has one.
  final String? groupId;

  /// Who paid the receipt (the group expense's creator); null without a
  /// group expense.
  final String? payerId;

  /// The group expense's saved shares (user id → kuruş): every member when
  /// it was saved, 0 for those on no item.
  final Map<String, int> groupShares;

  /// Everyone with a share row. A "Kişi…" item for all of them is shown as
  /// "Ortak".
  Set<String> get groupMemberIds => groupShares.keys.toSet();

  /// What each person pays for this receipt, as saved: their group share,
  /// plus the Ben part (after its discount) for the payer. Empty without a
  /// group expense.
  Map<String, int> get personTotals {
    final payer = payerId;
    if (payer == null) return const {};
    final mine = splitReceipt(
      receipt.items,
      discountKurus: receipt.discountKurus,
    ).mineKurus;
    return {...groupShares, payer: (groupShares[payer] ?? 0) + mine};
  }

  /// The photo in the private receipts bucket, if one was kept.
  final String? imagePath;
}

/// A receipts row with embedded `receipt_items(…, categories(…))` and
/// `expenses(badge)` → [SavedReceipt]. Items are sorted by position, as on
/// the paper receipt.
SavedReceipt savedReceiptFromRow(Map<String, dynamic> row) {
  final items = [
    for (final item in (row['receipt_items'] as List<dynamic>? ?? []))
      item as Map<String, dynamic>,
  ]..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
  final expenses = [
    for (final e in row['expenses'] as List<dynamic>? ?? const [])
      e as Map<String, dynamic>,
  ];
  final badge = expenses.isEmpty ? null : expenses.first['badge'] as String?;
  final groupExpense = expenses.where((e) => e['group_id'] != null).firstOrNull;
  return SavedReceipt(
    imagePath: row['image_path'] as String?,
    groupId: groupExpense?['group_id'] as String?,
    payerId: groupExpense?['user_id'] as String?,
    groupShares: {
      for (final s in groupExpense?['expense_shares'] as List<dynamic>? ?? [])
        (s as Map<String, dynamic>)['user_id'] as String:
            s['share_kurus'] as int,
    },
    receipt: ScannedReceipt(
      status: ScanStatus.ok,
      merchant: row['merchant_name'] as String,
      badge: badge,
      purchasedAt: DateTime.parse(row['purchased_at'] as String).toLocal(),
      totalKurus: row['total_kurus'] as int,
      discountKurus: row['discount_kurus'] as int? ?? 0,
      items: [
        for (final item in items)
          ScannedItem(
            name: item['name'] as String,
            totalKurus: item['total_kurus'] as int,
            category: ExpenseCategory.fromRow(
              item['categories'] as Map<String, dynamic>?,
            ),
            // numeric arrives as a JSON number (int or double).
            quantity: (item['quantity'] as num?)?.toDouble(),
            shared: item['is_shared'] as bool? ?? false,
            sharedWith: switch (item['shared_with']) {
              final List<dynamic> ids => [for (final id in ids) id as String],
              _ => null,
            },
          ),
      ],
    ),
  );
}

/// Who a saved receipt item is for (task 38): "Ben", "Ortak", or the names
/// of its people ("Sen, Muhammed"). A "Kişi…" list of everyone in
/// [groupMemberIds] reads "Ortak". [nameOf] gives a member's name.
String itemOwnerLabel(
  ScannedItem item, {
  required Set<String> groupMemberIds,
  required String? me,
  required String Function(String userId) nameOf,
}) {
  final people = item.sharedWith;
  if (!item.shared) return currentL10n.commonYou;
  if (people == null ||
      (people.length == groupMemberIds.length &&
          groupMemberIds.containsAll(people))) {
    return currentL10n.historyFilterShared;
  }
  return [
    for (final id in people) id == me ? currentL10n.commonYou : nameOf(id),
  ].join(', ');
}
