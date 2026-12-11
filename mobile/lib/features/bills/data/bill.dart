import '../../../core/models/bill_type.dart';
import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';

// BillType lives in core/models (expenses use it too); re-exported so bill
// code keeps importing just this file.
export '../../../core/models/bill_type.dart';

class Bill {
  const Bill({
    required this.id,
    required this.type,
    required this.amountKurus,
    required this.dueDate,
    required this.owner,
    this.paidAt,
  });

  final String id;
  final BillType type;

  /// In kuruş.
  final int amountKurus;
  final DateTime dueDate;
  final ExpenseOwner owner;

  /// Null while unpaid.
  final DateTime? paidAt;

  bool get isPaid => paidAt != null;

  Bill copyWith({required DateTime? paidAt}) => Bill(
    id: id,
    type: type,
    amountKurus: amountKurus,
    dueDate: dueDate,
    owner: owner,
    paidAt: paidAt,
  );
}

/// An expense that repeats every month on [dayOfMonth], e.g. rent.
class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.title,
    required this.amountKurus,
    required this.dayOfMonth,
    required this.category,
    required this.owner,
  }) : assert(dayOfMonth >= 1 && dayOfMonth <= 31);

  final String id;
  final String title;

  /// In kuruş.
  final int amountKurus;

  /// 1–31. In shorter months it falls on the last day.
  final int dayOfMonth;
  final ExpenseCategory category;
  final ExpenseOwner owner;
}
