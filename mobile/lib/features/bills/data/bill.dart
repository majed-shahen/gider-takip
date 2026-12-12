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
    this.groupId,
    this.paidBy,
    this.company,
    this.periodMonth,
    this.imagePath,
  });

  final String id;
  final BillType type;

  /// In kuruş.
  final int amountKurus;
  final DateTime dueDate;
  final ExpenseOwner owner;

  /// Null while unpaid.
  final DateTime? paidAt;

  /// The group of a shared bill (null for a personal one). Any member sees
  /// and pays it; paying creates a group expense split equally.
  final String? groupId;

  /// Who marked it paid (for a group bill: the payer, the only one who can
  /// undo it). Null while unpaid.
  final String? paidBy;

  /// A scanned bill's provider ("CK Enerji"); null for a manual bill.
  final String? company;

  /// The month a scanned bill is for, as its 1st day; null when unknown.
  final DateTime? periodMonth;

  /// A scanned bill's photo in the private receipts bucket (my folder).
  final String? imagePath;

  bool get isPaid => paidAt != null;

  bool get isGroupBill => groupId != null;

  /// Paid ([paidAt] and [paidBy]) or unpaid again (both null).
  Bill copyWith({required DateTime? paidAt, String? paidBy}) => Bill(
    id: id,
    type: type,
    amountKurus: amountKurus,
    dueDate: dueDate,
    owner: owner,
    paidAt: paidAt,
    groupId: groupId,
    paidBy: paidAt == null ? null : paidBy,
    company: company,
    periodMonth: periodMonth,
    imagePath: imagePath,
  );
}

/// An expense that repeats every month on [dayOfMonth], e.g. rent. A
/// personal one is recorded as my expense; a group one (0012) as a group
/// expense paid by [payerId] and split equally between the current members.
class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.title,
    required this.amountKurus,
    required this.dayOfMonth,
    required this.category,
    required this.owner,
    this.groupId,
    this.payerId,
  }) : assert(dayOfMonth >= 1 && dayOfMonth <= 31);

  final String id;
  final String title;

  /// In kuruş.
  final int amountKurus;

  /// 1–31. In shorter months it falls on the last day.
  final int dayOfMonth;
  final ExpenseCategory category;
  final ExpenseOwner owner;

  /// The group of a shared item; null for a personal one.
  final String? groupId;

  /// Who pays a shared item every month (a member of [groupId]). Null for a
  /// personal item, or when the payer's account was deleted.
  final String? payerId;

  bool get isShared => groupId != null;

  /// What the group owner can change (0012): amount, day and payer.
  RecurringExpense copyWith({
    int? amountKurus,
    int? dayOfMonth,
    String? payerId,
  }) => RecurringExpense(
    id: id,
    title: title,
    amountKurus: amountKurus ?? this.amountKurus,
    dayOfMonth: dayOfMonth ?? this.dayOfMonth,
    category: category,
    owner: owner,
    groupId: groupId,
    payerId: payerId ?? this.payerId,
  );
}
