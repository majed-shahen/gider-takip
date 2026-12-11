import 'package:flutter/material.dart';

import '../models/expense.dart';
import 'icon_tile.dart';
import 'merchant_logo.dart';

/// The tile on the left of an expense row (Home, Geçmiş). One rule for all:
///
/// 1. a known chain's logo ([MerchantLogo]),
/// 2. else, for a paid bill, the bill type's icon (as on Faturalar),
/// 3. else, for a receipt, its text badge (e.g. an unknown shop "KAHV"),
/// 4. else the category icon (manual and bank expenses).
///
/// Bank SMS merchant names are messy, so bank expenses never show a text
/// badge. The badge text is also what the logo falls back to while loading
/// or offline.
class ExpenseLeadingTile extends StatelessWidget {
  const ExpenseLeadingTile(this.expense, {super.key});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    return MerchantLogo(
      merchant: expense.title,
      badge: expense.badge,
      fallback: _fallback(),
    );
  }

  Widget _fallback() {
    final billType = expense.billType;
    if (billType != null) {
      return IconTile.icon(billType.icon, colors: billType.colors);
    }
    final badge = expense.badge;
    if (expense.source == ExpenseSource.receipt &&
        badge != null &&
        badge.isNotEmpty) {
      return IconTile.text(badge, colors: expense.category.colors);
    }
    return IconTile.icon(
      expense.category.icon,
      colors: expense.category.colors,
    );
  }
}
