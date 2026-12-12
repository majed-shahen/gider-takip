import '../../../core/models/expense_category.dart';
import 'scanned_receipt.dart';

/// A receipt that is already saved (public.receipts + its items), for the
/// receipt detail on Geçmiş. The content is a [ScannedReceipt], so the
/// same math (splitReceipt) and widgets work on it.
class SavedReceipt {
  const SavedReceipt({required this.receipt, this.imagePath});

  final ScannedReceipt receipt;

  /// The photo in the private receipts bucket, if one was kept.
  final String? imagePath;
}

/// A receipts row with embedded `receipt_items(…, categories(key))` and
/// `expenses(badge)` → [SavedReceipt]. Items are sorted by position, as on
/// the paper receipt.
SavedReceipt savedReceiptFromRow(Map<String, dynamic> row) {
  final items = [
    for (final item in (row['receipt_items'] as List<dynamic>? ?? []))
      item as Map<String, dynamic>,
  ]..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
  final expenses = row['expenses'] as List<dynamic>? ?? const [];
  final badge = expenses.isEmpty
      ? null
      : (expenses.first as Map<String, dynamic>)['badge'] as String?;
  return SavedReceipt(
    imagePath: row['image_path'] as String?,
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
            category: ExpenseCategory.fromKey(
              (item['categories'] as Map<String, dynamic>?)?['key'] as String?,
            ),
            // numeric arrives as a JSON number (int or double).
            quantity: (item['quantity'] as num?)?.toDouble(),
            shared: item['is_shared'] as bool? ?? false,
          ),
      ],
    ),
  );
}
