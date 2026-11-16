import 'package:flutter/material.dart';

import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/theme/app_colors.dart';

enum BillType {
  elektrik('Elektrik', Icons.bolt_outlined, CategoryColor.fatura, 'El'),
  su('Su', Icons.water_drop_outlined, CategoryColor.temizlik, 'Su'),
  dogalgaz(
    'Doğalgaz',
    Icons.local_fire_department_outlined,
    CategoryColor.yemeIcme,
    'Dğ',
  ),
  internet('İnternet', Icons.wifi, CategoryColor.ulasim, 'İn'),
  diger('Diğer', Icons.receipt_outlined, CategoryColor.neutral, null);

  const BillType(this.label, this.icon, this.colors, this.badge);

  final String label;
  final IconData icon;
  final CategoryColor colors;

  /// Icon-tile text for the expense created when the bill is paid.
  final String? badge;
}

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
