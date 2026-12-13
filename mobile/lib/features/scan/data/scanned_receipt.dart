import '../../../core/models/expense_category.dart';
import '../../../core/utils/text_utils.dart';

/// What the scan-receipt Edge Function found on the photo.
enum ScanStatus {
  ok,

  /// Blurry, too dark, cut off...
  unreadable,

  /// The photo shows something else.
  notReceipt,
}

/// Something the user should check on Tarama Sonucu.
enum ScanWarning {
  /// An item line had no readable price (its amount is 0).
  priceMissing,

  /// Quantity × unit price didn't match the item's line total.
  quantityMismatch,

  /// No date on the receipt; the scan time is used.
  dateMissing,

  /// No readable "TOPLAM".
  totalMissing,

  /// The server moved a "last year" date into this year (task 43).
  yearCorrected,
}

const _warningKeys = {
  'price_missing': ScanWarning.priceMissing,
  'quantity_mismatch': ScanWarning.quantityMismatch,
  'date_missing': ScanWarning.dateMissing,
  'total_missing': ScanWarning.totalMissing,
  'year_corrected': ScanWarning.yearCorrected,
};

/// One product line of a scanned receipt, as the user is reviewing it.
class ScannedItem {
  const ScannedItem({
    required this.name,
    required this.totalKurus,
    required this.category,
    this.rawName,
    this.quantity,
    this.shared = false,
    this.sharedWith,
    this.warning,
  }) : assert(totalKurus >= 0),
       assert(sharedWith == null || shared);

  /// Readable Turkish name, e.g. "Süt 1L".
  final String name;

  /// The line as printed, e.g. "SUT 1L" (shown under the name when
  /// editing). Null for items the user added.
  final String? rawName;

  /// Amount or weight (2, 0.75 kg...). Not money, so a double is fine.
  final double? quantity;

  /// Line total in kuruş, after a discount printed under this item.
  final int totalKurus;

  final ExpenseCategory category;

  /// "Ortak" on Tarama Sonucu: bought for the group (needs a group).
  final bool shared;

  /// "Kişi…" (task 38): the user ids this shared item is for. Null for "Ben"
  /// and for "Ortak" (every member of the group).
  final List<String>? sharedWith;

  final ScanWarning? warning;

  ScannedItem copyWith({
    String? name,
    int? totalKurus,
    ExpenseCategory? category,
    bool? shared,
  }) => ScannedItem(
    name: name ?? this.name,
    rawName: rawName,
    quantity: quantity,
    totalKurus: totalKurus ?? this.totalKurus,
    category: category ?? this.category,
    shared: shared ?? this.shared,
    sharedWith: shared == false ? null : sharedWith,
    // An edit by the user answers the warning.
    warning: null,
  );

  /// Ben ↔ Ortak ([people] null), or "Kişi…" ([people] given, [shared]
  /// true). Unlike [copyWith] it keeps the warning: who the item is for says
  /// nothing about whether it was read right.
  ScannedItem withShared(bool shared, {List<String>? people}) => ScannedItem(
    name: name,
    rawName: rawName,
    quantity: quantity,
    totalKurus: totalKurus,
    category: category,
    shared: shared,
    sharedWith: shared ? people : null,
    warning: warning,
  );

  factory ScannedItem.fromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'] as num?;
    return ScannedItem(
      rawName: json['raw_name'] as String?,
      name: _requireText(json['name'], 'item name'),
      quantity: quantity?.toDouble(),
      totalKurus: _requireKurus(json['total_kurus'], 'item total'),
      category: ExpenseCategory.fromKey(json['category'] as String?),
      warning: _warningKeys[json['warning']],
    );
  }
}

/// The scan-receipt Edge Function's answer (the contract with
/// supabase/functions/scan-receipt). All money is already kuruş: the
/// function parses the printed amounts ("38,50"), never the model.
class ScannedReceipt {
  const ScannedReceipt({
    required this.status,
    this.merchant = '',
    this.badge,
    this.purchasedAt,
    this.totalKurus = 0,
    this.discountKurus = 0,
    this.items = const [],
    this.warnings = const {},
    this.model,
  });

  final ScanStatus status;

  /// e.g. "ŞOK Market".
  final String merchant;

  /// Short icon-tile text, e.g. "ŞOK".
  final String? badge;

  /// As printed; null when the receipt shows no date ([warnings] then has
  /// [ScanWarning.dateMissing]).
  final DateTime? purchasedAt;

  /// "TOPLAM" as printed, in kuruş.
  final int totalKurus;

  /// A discount for the whole receipt (not one item), in kuruş.
  final int discountKurus;

  final List<ScannedItem> items;
  final Set<ScanWarning> warnings;

  /// Which model read it (stored in receipts.ai_model).
  final String? model;

  ScannedReceipt copyWith({List<ScannedItem>? items}) => ScannedReceipt(
    status: status,
    merchant: merchant,
    badge: badge,
    purchasedAt: purchasedAt,
    totalKurus: totalKurus,
    discountKurus: discountKurus,
    items: items ?? this.items,
    warnings: warnings,
    model: model,
  );

  /// Throws [FormatException] for an answer that doesn't fit the contract
  /// (handled like a failed scan).
  factory ScannedReceipt.fromJson(Map<String, dynamic> json) {
    final status = switch (json['status']) {
      'ok' => ScanStatus.ok,
      'unreadable' => ScanStatus.unreadable,
      'not_receipt' => ScanStatus.notReceipt,
      final other => throw FormatException('Unknown scan status: $other'),
    };
    if (status != ScanStatus.ok) return ScannedReceipt(status: status);

    final rawItems = json['items'];
    if (rawItems is! List) throw const FormatException('items missing');
    final purchasedAt = json['purchased_at'] as String?;
    final badge = (json['badge'] as String?)?.trim();

    return ScannedReceipt(
      status: status,
      merchant: _requireText(json['merchant'], 'merchant'),
      badge: badge == null || badge.isEmpty ? null : badge,
      purchasedAt: purchasedAt == null
          ? null
          : DateTime.parse(purchasedAt).toLocal(),
      totalKurus: _requireKurus(json['total_kurus'], 'total'),
      discountKurus: _requireKurus(json['discount_kurus'] ?? 0, 'discount'),
      items: [
        for (final item in rawItems)
          ScannedItem.fromJson(item as Map<String, dynamic>),
      ],
      warnings: {
        for (final w in (json['warnings'] as List?) ?? const [])
          ?_warningKeys[w],
      },
      model: json['model'] as String?,
    );
  }
}

String _requireText(Object? value, String what) {
  final text = (value as String?)?.trim();
  if (text == null || text.isEmpty) throw FormatException('$what missing');
  return text;
}

int _requireKurus(Object? value, String what) {
  if (value is! int || value < 0) {
    throw FormatException('$what must be kuruş (int >= 0), got $value');
  }
  return value;
}

/// The name for price comparison later (receipt_items.normalized_name):
/// lowercase, without Turkish letters, single spaces.
/// "Süt  1L" → "sut 1l", "ŞAMPUAN" → "sampuan", "IŞIK" → "isik".
String normalizeItemName(String name) {
  const fold = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u'};
  final lower = trLower(name);
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(fold[char] ?? char);
  }
  return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}
