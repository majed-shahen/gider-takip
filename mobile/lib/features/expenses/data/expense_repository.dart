import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/bill_type.dart';
import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/models/receipt_category_parts.dart';
import '../../../core/utils/debug_log.dart';
import '../../groups/data/equal_split.dart';

/// Reads and writes the signed-in user's expenses: personal ones, and group
/// expenses they have a share in. The app uses
/// [SupabaseExpenseRepository]; tests use a fake. Methods throw on error;
/// the original error is logged in debug builds.
abstract class ExpenseRepository {
  /// Personal expenses (group_id is null), newest first.
  Future<List<Expense>> fetchPersonal(String userId);

  /// Group expenses of my current groups that I have a share in, with my
  /// share ([Expense.shareKurus]), newest first.
  Future<List<Expense>> fetchMyShares(String userId);

  /// add_group_expense: [expense] paid by me in [groupId], split equally
  /// between the group's current members. With [people] ("Kişiye özel",
  /// task 38) only between them (peopleSplit, add_group_expense_shares).
  /// Returns it with my share.
  Future<Expense> addGroupExpense(
    String userId,
    String groupId,
    Expense expense, {
    List<String>? people,
  });

  /// Saves [expense] and returns it with its database id.
  Future<Expense> add(String userId, Expense expense);

  /// Saves this month's recurring expenses (rent...). One that already exists
  /// for its recurring item and month is skipped, never duplicated.
  Future<void> addRecurring(String userId, List<Expense> expenses);

  /// record_group_recurring (0012): records this month's expense of every
  /// due shared recurring item of my groups, paid by the item's payer and
  /// split equally. Already recorded months and items whose payer left are
  /// skipped. Returns how many were recorded.
  Future<int> recordGroupRecurring();

  /// Saves the changed title, amount, category, date and note of my
  /// personal [expense] and returns it as saved.
  Future<Expense> update(String userId, Expense expense);

  /// delete_expense (0018): deletes the expense with the app's rules (only
  /// the payer of a group expense; never a paid bill's or a recurring
  /// item's; a receipt's other side is kept). Returns the receipt photo to
  /// delete from Storage, or null.
  Future<String?> delete(String expenseId);
}

/// public.expenses via PostgREST. RLS (0004/0007) lets a user see and write
/// their own personal rows, and read the expenses of their current groups.
class SupabaseExpenseRepository implements ExpenseRepository {
  SupabaseExpenseRepository(this._db, this._categories);

  final SupabaseClient _db;
  final CategoryLookup _categories;

  static const _table = 'expenses';

  /// The columns [expenseFromRow] needs; the category (categoryEmbed) and, for a paid
  /// bill, the bill's type come along (embedded through the foreign keys).
  /// A receipt expense also brings its receipt's items with their
  /// categories (for the per-item category totals, task 30).
  static const _columns =
      'id, user_id, created_by, title, amount_kurus, spent_at, note, badge, source, group_id, '
      'bill_id, recurring_id, receipt_id, $categoryEmbed, bills(type), '
      'receipts(receipt_items(total_kurus, is_shared, shared_with, $categoryEmbed))';

  @override
  Future<List<Expense>> fetchPersonal(String userId) =>
      logErrors('ExpenseRepository.fetchPersonal', () async {
        final rows = await _db
            .from(_table)
            .select(_columns)
            .eq('user_id', userId)
            .isFilter('group_id', null)
            .order('spent_at', ascending: false)
            .order('created_at', ascending: false);
        return [for (final row in rows) expenseFromRow(row)];
      });

  /// [_columns] plus my row of expense_shares. `!inner` keeps only the
  /// expenses that have such a row: the filter below picks mine.
  static const _sharedColumns =
      '$_columns, expense_shares!inner(user_id, share_kurus)';

  @override
  Future<List<Expense>> fetchMyShares(String userId) =>
      logErrors('ExpenseRepository.fetchMyShares', () async {
        final rows = await _db
            .from(_table)
            .select(_sharedColumns)
            .not('group_id', 'is', null)
            .eq('expense_shares.user_id', userId)
            // Task 44b: a part waiting for approval counts nowhere (0024).
            .eq('approval', 'approved')
            .eq('expense_shares.approval', 'approved')
            .order('spent_at', ascending: false)
            .order('created_at', ascending: false);
        return [for (final row in rows) expenseFromRow(row)];
      });

  @override
  Future<Expense> addGroupExpense(
    String userId,
    String groupId,
    Expense expense, {
    List<String>? people,
  }) => logErrors('ExpenseRepository.addGroupExpense', () async {
    final id = await _db.rpc(
      people == null ? 'add_group_expense' : 'add_group_expense_shares',
      params: {
        'p_group_id': groupId,
        'p_title': expense.title,
        'p_amount_kurus': expense.amountKurus,
        'p_category_id': await _categories.idFor(expense.category),
        'p_spent_at': expense.date.toUtc().toIso8601String(),
        'p_note': expense.note,
        if (people != null)
          'p_shares': peopleSplit(expense.amountKurus, people, userId),
      },
    ) as String;
    final row = await _db
        .from(_table)
        .select(_sharedColumns)
        .eq('id', id)
        .eq('expense_shares.user_id', userId)
        .single();
    return expenseFromRow(row);
  });

  @override
  Future<Expense> add(String userId, Expense expense) =>
      logErrors('ExpenseRepository.add', () async {
        final row = await _db
            .from(_table)
            .insert(await _toRow(userId, expense))
            .select(_columns)
            .single();
        return expenseFromRow(row);
      });

  @override
  Future<void> addRecurring(String userId, List<Expense> expenses) =>
      logErrors('ExpenseRepository.addRecurring', () async {
        if (expenses.isEmpty) return;
        // ON CONFLICT DO NOTHING on the plain unique constraint
        // expenses_recurring_month_unique (recurring_id, recurring_month).
        await _db
            .from(_table)
            .upsert(
              [for (final e in expenses) await _toRow(userId, e)],
              onConflict: 'recurring_id,recurring_month',
              ignoreDuplicates: true,
            );
      });

  @override
  Future<int> recordGroupRecurring() => logErrors(
    'ExpenseRepository.recordGroupRecurring',
    () async => await _db.rpc('record_group_recurring') as int,
  );

  @override
  Future<Expense> update(String userId, Expense expense) =>
      logErrors('ExpenseRepository.update', () async {
        final row = await _db
            .from(_table)
            .update({
              'title': expense.title,
              'amount_kurus': expense.amountKurus,
              'category_id': await _categories.idFor(expense.category),
              'spent_at': expense.date.toUtc().toIso8601String(),
              'note': expense.note,
            })
            .eq('id', expense.id)
            .eq('user_id', userId)
            .select(_columns)
            .single();
        return expenseFromRow(row);
      });

  @override
  Future<String?> delete(String expenseId) => logErrors(
    'ExpenseRepository.delete',
    () async =>
        await _db.rpc('delete_expense', params: {'p_expense_id': expenseId})
            as String?,
  );

  Future<Map<String, Object?>> _toRow(String userId, Expense expense) async =>
      expenseToRow(
        expense,
        userId: userId,
        categoryId: await _categories.idFor(expense.category),
      );
}

/// A public.expenses row (with its embedded category, and for a group
/// expense my `expense_shares` row) → [Expense].
Expense expenseFromRow(Map<String, dynamic> row) {
  final category = row['categories'] as Map<String, dynamic>?;
  final bill = row['bills'] as Map<String, dynamic>?;
  // One-to-many, so a list; filtered to my row (at most one).
  final shares = row['expense_shares'] as List<dynamic>?;
  final myRow = shares == null || shares.isEmpty
      ? null
      : shares.first as Map<String, dynamic>;
  final myShare = myRow?['share_kurus'] as int?;
  final groupId = row['group_id'] as String?;
  // The items of this expense's side of the receipt: "Ortak" items for the
  // group expense, "Ben" items for the personal one.
  final receipt = row['receipts'] as Map<String, dynamic>?;
  final sideRows = [
    for (final item in (receipt?['receipt_items'] as List<dynamic>?) ?? [])
      if ((item as Map<String, dynamic>)['is_shared'] == (groupId != null))
        item,
  ];
  // Task 38: a group receipt with "Kişi…" items counts my part of each
  // item (0019); older ones the whole items, scaled to my share (0013).
  final myId = myRow?['user_id'] as String?;
  final custom =
      groupId != null &&
      myId != null &&
      sideRows.any((i) => i['shared_with'] != null);
  final items = [
    for (final item in sideRows)
      (
        category: ExpenseCategory.fromRow(
          item['categories'] as Map<String, dynamic>?,
        ),
        totalKurus: custom
            ? myItemPart(
                totalKurus: item['total_kurus'] as int,
                people: [
                  for (final id in item['shared_with'] as List<dynamic>? ?? [])
                    id as String,
                ],
                myId: myId,
                iPaid: row['user_id'] == myId,
              )
            : item['total_kurus'] as int,
      ),
  ];
  return Expense(
    id: row['id'] as String,
    title: row['title'] as String,
    // bigint arrives as a JSON integer → Dart int, never double.
    amountKurus: row['amount_kurus'] as int,
    category: ExpenseCategory.fromRow(category),
    // Stored as an instant; shown in the phone's local time.
    date: DateTime.parse(row['spent_at'] as String).toLocal(),
    owner: row['group_id'] == null ? ExpenseOwner.me : ExpenseOwner.shared,
    source: ExpenseSource.values.byName(row['source'] as String),
    note: row['note'] as String?,
    badge: row['badge'] as String?,
    billId: row['bill_id'] as String?,
    billType: BillType.fromName(bill?['type'] as String?),
    recurringId: row['recurring_id'] as String?,
    groupId: groupId,
    shareKurus: myShare,
    receiptId: row['receipt_id'] as String?,
    receiptItems: items,
    receiptItemsAreMine: custom,
    // Rows from before 0023 have no creator: the payer entered them.
    createdBy: (row['created_by'] ?? row['user_id']) as String?,
    paidBy: row['user_id'] as String?,
  );
}

/// [Expense] → the columns to insert. Always personal (group_id null): shared
/// expenses come with groups.
Map<String, Object?> expenseToRow(
  Expense expense, {
  required String userId,
  required String categoryId,
}) {
  final date = expense.date;
  return {
    'user_id': userId,
    'title': expense.title,
    'amount_kurus': expense.amountKurus,
    'category_id': categoryId,
    // The exact instant (local midnight for a picked day), so the day and
    // month are right in any time zone.
    'spent_at': date.toUtc().toIso8601String(),
    'note': expense.note,
    'badge': expense.badge,
    'source': expense.source.name,
    'bill_id': expense.billId,
    'recurring_id': expense.recurringId,
    // Which month a recurring expense belongs to: always the 1st.
    'recurring_month': expense.recurringId == null
        ? null
        : '${date.year.toString().padLeft(4, '0')}-'
              '${date.month.toString().padLeft(2, '0')}-01',
  };
}
