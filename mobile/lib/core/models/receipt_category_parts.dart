import 'expense_category.dart';

/// One receipt item, as far as category totals care: its category and its
/// total after its own item discount.
typedef CategoryItem = ({ExpenseCategory category, int totalKurus});

/// Task 38: my part of a shared receipt item of [totalKurus] for [people]
/// (user ids), as the monthly_category_totals view (0019) counts it:
/// totalKurus ~/ n, plus the leftover totalKurus % n when I paid
/// ([iPaid]). 0 when I'm not one of [people].
int myItemPart({
  required int totalKurus,
  required List<String> people,
  required String myId,
  required bool iPaid,
}) {
  if (!people.contains(myId)) return 0;
  final n = people.length;
  return totalKurus ~/ n + (iPaid ? totalKurus % n : 0);
}

/// What one receipt expense adds to each category FOR ME (task 30). The
/// same rule as the monthly_category_totals view (0013), so Bütçe and Rapor
/// agree to the kuruş:
///
/// 1. [items] are the items of this expense's side (the "Ben" items for the
///    personal expense, the "Ortak" items for the group one), summed per
///    category; largest first, ties by category key.
/// 2. The expense's discount (item totals − [expenseKurus]) comes off the
///    largest category; if it's bigger, the rest comes off the next one, and
///    so on. No category goes below 0.
/// 3. [myKurus] (my share of a group expense, or the whole amount) is spread
///    over the categories in proportion, rounded down; the leftover kuruş go
///    to the largest category. So the parts always add up to [myKurus].
///
/// Without usable items (no items, or they total 0) everything counts under
/// [fallback], the expense's own category.
Map<ExpenseCategory, int> receiptCategoryParts(
  List<CategoryItem> items, {
  required int expenseKurus,
  required int myKurus,
  required ExpenseCategory fallback,
}) {
  final totals = <ExpenseCategory, int>{};
  for (final item in items) {
    totals[item.category] = (totals[item.category] ?? 0) + item.totalKurus;
  }
  final sideTotal = totals.values.fold(0, (a, b) => a + b);
  if (sideTotal <= 0 || expenseKurus <= 0) return {fallback: myKurus};

  // Largest first; ties by key (SQL: order by total desc, key collate "C").
  final ranked = totals.entries.toList()
    ..sort((a, b) {
      final byTotal = b.value.compareTo(a.value);
      return byTotal != 0 ? byTotal : a.key.key.compareTo(b.key.key);
    });

  // 2. The discount, from the largest category down.
  var discount = sideTotal - expenseKurus;
  final afterDiscount = <ExpenseCategory, int>{};
  for (final e in ranked) {
    final take = discount <= 0 ? 0 : (discount < e.value ? discount : e.value);
    afterDiscount[e.key] = e.value - take;
    discount -= take;
  }
  // An expense larger than its items (not expected): the rest goes to the
  // largest category, so the parts still add up.
  if (discount < 0) {
    afterDiscount[ranked.first.key] =
        afterDiscount[ranked.first.key]! - discount;
  }

  // 3. My part of each, leftover to the largest category.
  final parts = <ExpenseCategory, int>{};
  var given = 0;
  for (final e in ranked) {
    final part = myKurus * afterDiscount[e.key]! ~/ expenseKurus;
    parts[e.key] = part;
    given += part;
  }
  parts[ranked.first.key] = parts[ranked.first.key]! + (myKurus - given);
  parts.removeWhere((_, kurus) => kurus == 0);
  return parts;
}
