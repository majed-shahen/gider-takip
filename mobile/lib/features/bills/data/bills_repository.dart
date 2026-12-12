import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/debug_log.dart';
import 'bill.dart';
import 'recurring_logic.dart';

/// Reads and writes the signed-in user's bills (personal ones and those of
/// their groups) and recurring expenses (personal ones and those of their
/// groups). The app uses [SupabaseBillsRepository]; tests use a fake.
/// Methods throw on error; the original error is logged in debug builds.
abstract class BillsRepository {
  /// My personal bills and the bills of my current groups, by due date.
  Future<List<Bill>> fetchBills(String userId);

  /// Saves [bill] (with its group, if any) and returns it with its id.
  Future<Bill> addBill(String userId, Bill bill);

  /// Marks [bill] paid and records its expense in one transaction
  /// (mark_bill_paid, 0009/0011): a personal expense, or for a group bill a
  /// group expense paid by me and split equally. Returns the expense id.
  /// Paying a paid bill again returns the same expense.
  Future<String> markPaid(Bill bill);

  /// Removes the bill's expense and marks it unpaid (undo_bill_paid). A
  /// group bill only by whoever paid it (`only_payer_can_undo`, 0011).
  Future<void> undoPaid(String billId);

  /// Active recurring expenses (rent...): my personal ones and those of my
  /// current groups.
  Future<List<RecurringExpense>> fetchRecurring(String userId);

  /// Saves [recurring] (with its group and payer, if shared) and returns it
  /// with its database id. A shared one only by the group owner (0012).
  Future<RecurringExpense> addRecurring(
    String userId,
    RecurringExpense recurring,
  );

  /// Saves the amount, day and payer of [recurring]. For a shared item only
  /// the group owner may (0012); anyone else gets an error.
  Future<RecurringExpense> updateRecurring(RecurringExpense recurring);

  /// Stops [recurringId]: no more monthly expenses. Expenses already
  /// recorded stay.
  Future<void> stopRecurring(String recurringId);
}

class SupabaseBillsRepository implements BillsRepository {
  SupabaseBillsRepository(this._db, this._categories);

  final SupabaseClient _db;
  final CategoryLookup _categories;

  static const _billColumns =
      'id, type, amount_kurus, due_date, paid_at, paid_by, group_id, '
      'company, period_month, image_path';
  static const _recurringColumns =
      'id, title, amount_kurus, day_of_month, group_id, payer_id, '
      'categories(key)';

  @override
  Future<List<Bill>> fetchBills(String userId) =>
      logErrors('BillsRepository.fetchBills', () async {
        // Mine, or a group's: RLS (0004) shows group bills only of groups
        // I'm a current member of.
        final rows = await _db
            .from('bills')
            .select(_billColumns)
            .or('user_id.eq.$userId,group_id.not.is.null')
            .order('due_date');
        return [for (final row in rows) billFromRow(row)];
      });

  @override
  Future<Bill> addBill(String userId, Bill bill) =>
      logErrors('BillsRepository.addBill', () async {
        final period = bill.periodMonth;
        try {
          final row = await _db
              .from('bills')
              .insert({
                // A scanned bill comes with an id made on the phone, so
                // saving again after a lost answer finds the same row.
                if (bill.id.isNotEmpty) 'id': bill.id,
                'user_id': userId,
                'type': bill.type.name,
                'amount_kurus': bill.amountKurus,
                'due_date': dateOnlyString(bill.dueDate),
                'group_id': bill.groupId,
                'company': bill.company,
                'period_month': period == null
                    ? null
                    : dateOnlyString(DateTime(period.year, period.month)),
                'image_path': bill.imagePath,
              })
              .select(_billColumns)
              .single();
          return billFromRow(row);
        } on PostgrestException catch (error) {
          // 23505: that id is already saved (the first try went through).
          if (error.code != '23505' || bill.id.isEmpty) rethrow;
          final row = await _db
              .from('bills')
              .select(_billColumns)
              .eq('id', bill.id)
              .single();
          return billFromRow(row);
        }
      });

  @override
  Future<String> markPaid(Bill bill) => logErrors(
    'BillsRepository.markPaid',
    () async => await _db.rpc(
      'mark_bill_paid',
      params: {
        'p_bill_id': bill.id,
        'p_title': paidBillTitle(bill),
        // No text badge: the expense shows the bill type's icon, read
        // from the linked bill (expenseFromRow).
        'p_badge': null,
      },
    ) as String,
  );

  @override
  Future<void> undoPaid(String billId) => logErrors(
    'BillsRepository.undoPaid',
    () => _db.rpc('undo_bill_paid', params: {'p_bill_id': billId}),
  );

  @override
  Future<List<RecurringExpense>> fetchRecurring(String userId) =>
      logErrors('BillsRepository.fetchRecurring', () async {
        // Mine, or a group's: RLS (0004) shows group items only of groups
        // I'm a current member of.
        final rows = await _db
            .from('recurring_expenses')
            .select(_recurringColumns)
            .or('user_id.eq.$userId,group_id.not.is.null')
            .eq('is_active', true)
            .order('created_at');
        return [for (final row in rows) recurringFromRow(row)];
      });

  @override
  Future<RecurringExpense> addRecurring(
    String userId,
    RecurringExpense recurring,
  ) => logErrors('BillsRepository.addRecurring', () async {
    final categoryId = await _categories.idFor(recurring.category);
    final row = await _ownerOnly(
      () => _db
          .from('recurring_expenses')
          .insert({
            'user_id': userId,
            'title': recurring.title,
            'amount_kurus': recurring.amountKurus,
            'day_of_month': recurring.dayOfMonth,
            'category_id': categoryId,
            'group_id': recurring.groupId,
            'payer_id': recurring.payerId,
          })
          .select(_recurringColumns)
          .single(),
    );
    return recurringFromRow(row);
  });

  @override
  Future<RecurringExpense> updateRecurring(RecurringExpense recurring) =>
      logErrors('BillsRepository.updateRecurring', () async {
        // RLS hides the row from anyone who may not change it, so .single()
        // fails instead of silently updating nothing.
        final row = await _ownerOnly(
          () => _db
              .from('recurring_expenses')
              .update({
                'amount_kurus': recurring.amountKurus,
                'day_of_month': recurring.dayOfMonth,
                'payer_id': recurring.payerId,
              })
              .eq('id', recurring.id)
              .select(_recurringColumns)
              .single(),
        );
        return recurringFromRow(row);
      });

  @override
  Future<void> stopRecurring(String recurringId) =>
      logErrors('BillsRepository.stopRecurring', () async {
        await _ownerOnly(
          () => _db
              .from('recurring_expenses')
              .update({'is_active': false})
              .eq('id', recurringId)
              .select('id')
              .single(),
        );
      });

  /// A shared recurring item may only be written by the group owner, with a
  /// payer who is a current member (0012). RLS refuses anything else: an
  /// insert with 42501, an update by hiding the row (.single() → PGRST116).
  /// Both become [onlyOwnerRecurringCode], which has a Turkish message.
  static Future<T> _ownerOnly<T>(Future<T> Function() write) async {
    try {
      return await write();
    } on PostgrestException catch (e) {
      if (e.code == '42501' || e.code == 'PGRST116') {
        throw const PostgrestException(message: onlyOwnerRecurringCode);
      }
      rethrow;
    }
  }
}

/// See [SupabaseBillsRepository._ownerOnly].
const onlyOwnerRecurringCode = 'only_owner_edits_recurring';

/// "2026-11-18" for a Postgres `date` column (local calendar day).
String dateOnlyString(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

Bill billFromRow(Map<String, dynamic> row) {
  final paidAt = row['paid_at'] as String?;
  return Bill(
    id: row['id'] as String,
    type: BillType.values.byName(row['type'] as String),
    amountKurus: row['amount_kurus'] as int,
    // A `date` ("2026-11-18") parses as local midnight of that day.
    dueDate: DateTime.parse(row['due_date'] as String),
    owner: row['group_id'] == null ? ExpenseOwner.me : ExpenseOwner.shared,
    paidAt: paidAt == null ? null : DateTime.parse(paidAt).toLocal(),
    groupId: row['group_id'] as String?,
    paidBy: row['paid_by'] as String?,
    company: row['company'] as String?,
    periodMonth: switch (row['period_month']) {
      final String month => DateTime.parse(month),
      _ => null,
    },
    imagePath: row['image_path'] as String?,
  );
}

RecurringExpense recurringFromRow(Map<String, dynamic> row) {
  final category = row['categories'] as Map<String, dynamic>?;
  return RecurringExpense(
    id: row['id'] as String,
    title: row['title'] as String,
    amountKurus: row['amount_kurus'] as int,
    dayOfMonth: row['day_of_month'] as int,
    category: ExpenseCategory.fromKey(category?['key'] as String?),
    owner: row['group_id'] == null ? ExpenseOwner.me : ExpenseOwner.shared,
    groupId: row['group_id'] as String?,
    payerId: row['payer_id'] as String?,
  );
}
