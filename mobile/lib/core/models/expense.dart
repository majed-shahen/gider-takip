import '../l10n/l10n.dart';
import 'bill_type.dart';
import 'expense_category.dart';
import 'receipt_category_parts.dart';

export 'receipt_category_parts.dart' show CategoryItem;

/// Where an expense came from.
enum ExpenseSource {
  receipt,
  bank,
  manual;

  /// "Fişten okundu", in the app's language (task 51).
  String get label => switch (this) {
    receipt => currentL10n.sourceReceipt,
    bank => currentL10n.sourceBank,
    manual => currentL10n.sourceManual,
  };

  /// Compact form used in History subtitles.
  String get shortLabel => switch (this) {
    receipt => currentL10n.sourceReceiptShort,
    bank => currentL10n.sourceBankShort,
    manual => currentL10n.sourceManualShort,
  };
}

/// "Bu gider kime ait?"
enum ExpenseOwner { me, shared }

class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.amountKurus,
    required this.category,
    required this.date,
    required this.owner,
    required this.source,
    this.note,
    this.badge,
    this.billId,
    this.billType,
    this.recurringId,
    this.groupId,
    this.shareKurus,
    this.receiptId,
    this.receiptItems = const [],
    this.receiptItemsAreMine = false,
    this.createdBy,
    this.paidBy,
  });

  final String id;
  final String title;

  /// Always positive, in kuruş (₺183,40 = 18340).
  final int amountKurus;
  final ExpenseCategory category;
  final DateTime date;
  final ExpenseOwner owner;
  final ExpenseSource source;
  final String? note;

  /// Short text for the icon tile, e.g. "ŞOK". Shown only for receipt
  /// expenses from shops without a logo (see ExpenseLeadingTile).
  final String? badge;

  /// Set when this expense was created by paying a bill.
  final String? billId;

  /// That bill's type (read from the linked bill), for its icon. Null for
  /// expenses not linked to a bill.
  final BillType? billType;

  /// Set when this expense was generated from a recurring expense (rent...).
  final String? recurringId;

  /// The group of a shared expense (null for personal ones).
  final String? groupId;

  /// My part of a group expense (expense_shares.share_kurus). Null for
  /// personal expenses, which are all mine.
  final int? shareKurus;

  /// What this expense costs me: my share of a group expense, otherwise the
  /// whole amount. Totals, budgets and row amounts use this, so a ₺640 bill
  /// split three ways counts ₺213,33 (₺213,34 for the payer), not ₺640.
  int get myAmountKurus => shareKurus ?? amountKurus;

  /// The scanned receipt this expense came from (source receipt).
  final String? receiptId;

  /// The receipt's items of this expense's side ("Ben" items for a personal
  /// expense, "Ortak" items for a group one), with their categories. Empty
  /// for expenses without a receipt.
  final List<CategoryItem> receiptItems;

  /// Task 38: [receiptItems] already hold MY part of each item (a group
  /// receipt with "Kişi…" items, see myItemPart), so the expense counts as
  /// my share in [categoryParts].
  final bool receiptItemsAreMine;

  /// Who entered it (expenses.created_by, 0023). Null when unknown (e.g.
  /// not saved yet).
  final String? createdBy;

  /// Who paid it (expenses.user_id). Differs from [createdBy] for a receipt
  /// another member paid (task 44). Null when unknown.
  final String? paidBy;

  static const _keep = Object();

  /// A copy with the fields Düzenle can change. [note] may be set to null.
  Expense copyWith({
    String? title,
    int? amountKurus,
    ExpenseCategory? category,
    DateTime? date,
    Object? note = _keep,
  }) => Expense(
    id: id,
    title: title ?? this.title,
    amountKurus: amountKurus ?? this.amountKurus,
    category: category ?? this.category,
    date: date ?? this.date,
    owner: owner,
    source: source,
    note: identical(note, _keep) ? this.note : note as String?,
    badge: badge,
    billId: billId,
    billType: billType,
    recurringId: recurringId,
    groupId: groupId,
    shareKurus: shareKurus,
    receiptId: receiptId,
    receiptItems: receiptItems,
    receiptItemsAreMine: receiptItemsAreMine,
    createdBy: createdBy,
    paidBy: paidBy,
  );

  /// What this expense adds to each category for me (Bütçe, budget alerts):
  /// a receipt by its items' categories, with its discount on the largest
  /// one (receiptCategoryParts); anything else all under [category]. Adds up
  /// to [myAmountKurus].
  Map<ExpenseCategory, int> get categoryParts => receiptCategoryParts(
    receiptItems,
    expenseKurus: receiptItemsAreMine ? myAmountKurus : amountKurus,
    myKurus: myAmountKurus,
    fallback: category,
  );
}
