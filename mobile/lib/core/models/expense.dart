import 'expense_category.dart';

/// Where an expense came from.
enum ExpenseSource {
  receipt('Fişten okundu'),
  bank('Banka mesajı'),
  manual('Elle eklendi');

  const ExpenseSource(this.label);

  final String label;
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

  /// Short text for the icon tile, e.g. "ŞOK". When null the category icon
  /// is shown instead.
  final String? badge;
}
