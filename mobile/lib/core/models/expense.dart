import 'bill_type.dart';
import 'expense_category.dart';
import 'receipt_category_parts.dart';

export 'receipt_category_parts.dart' show CategoryItem;

/// Where an expense came from.
enum ExpenseSource {
  receipt('Fişten okundu', 'Fiş'),
  bank('Banka mesajı', 'Banka'),
  manual('Elle eklendi', 'Elle');

  const ExpenseSource(this.label, this.shortLabel);

  final String label;

  /// Compact form used in History subtitles.
  final String shortLabel;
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

  /// What this expense adds to each category for me (Bütçe, budget alerts):
  /// a receipt by its items' categories, with its discount on the largest
  /// one (receiptCategoryParts); anything else all under [category]. Adds up
  /// to [myAmountKurus].
  Map<ExpenseCategory, int> get categoryParts => receiptCategoryParts(
    receiptItems,
    expenseKurus: amountKurus,
    myKurus: myAmountKurus,
    fallback: category,
  );
}
