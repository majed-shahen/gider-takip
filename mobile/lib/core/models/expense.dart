import 'bill_type.dart';
import 'expense_category.dart';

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
}
