import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/utils/debug_log.dart';
import 'bank_transaction.dart';
import 'sms_parser.dart';

/// public.bank_transactions (0001, changed in 0017). The app uses
/// [SupabaseBankRepository]; tests use a fake.
abstract class BankRepository {
  /// The purchases waiting on BankAlert, newest first.
  Future<List<BankTransaction>> fetchPending(String userId);

  /// Saves new candidates as pending. A fingerprint that already exists
  /// (pending, saved or ignored) is skipped by the database, so the same
  /// SMS never comes back. Returns how many were new.
  Future<int> addCandidates(String userId, List<BankPurchase> purchases);

  /// Kaydet: the expense (personal, or a group expense of [groupId]) and the
  /// 'added' status in one transaction (save_bank_expense, 0017). Safe to
  /// retry. Returns the expense id. [spentAt] (task 41): count it on that
  /// date instead of the SMS's.
  Future<String> save(
    BankTransaction tx, {
    required ExpenseCategory category,
    String? groupId,
    DateTime? spentAt,
  });

  /// "Aynı harcama, birleştir": no new expense; linked to [expenseId].
  Future<void> merge(String txId, String expenseId);

  /// Yoksay.
  Future<void> ignore(String txId);
}

class SupabaseBankRepository implements BankRepository {
  SupabaseBankRepository(this._db, this._categories);

  final SupabaseClient _db;
  final CategoryLookup _categories;

  static const _table = 'bank_transactions';

  @override
  Future<List<BankTransaction>> fetchPending(String userId) =>
      logErrors('BankRepository.fetchPending', () async {
        final rows = await _db
            .from(_table)
            .select(
              'id, bank_name, merchant_raw, amount_kurus, occurred_at, kind',
            )
            .eq('user_id', userId)
            .eq('status', 'pending')
            .order('occurred_at', ascending: false);
        return [for (final row in rows) bankTransactionFromRow(row)];
      });

  @override
  Future<int> addCandidates(String userId, List<BankPurchase> purchases) =>
      logErrors('BankRepository.addCandidates', () async {
        if (purchases.isEmpty) return 0;
        final inserted = await _db
            .from(_table)
            .upsert(
              [
                for (final p in purchases)
                  {
                    'user_id': userId,
                    'bank_name': p.bank,
                    'merchant_raw': p.merchant,
                    'amount_kurus': p.amountKurus,
                    'occurred_at': p.occurredAt.toUtc().toIso8601String(),
                    'fingerprint': p.fingerprint,
                    'kind': p.kind.dbValue,
                  },
              ],
              onConflict: 'user_id,fingerprint',
              ignoreDuplicates: true,
            )
            .select('id');
        return inserted.length;
      });

  @override
  Future<String> save(
    BankTransaction tx, {
    required ExpenseCategory category,
    String? groupId,
    DateTime? spentAt,
  }) => logErrors('BankRepository.save', () async {
    // Task 41: another date ("Bu aya kaydet", "Tarihi değiştir") goes on
    // the transaction first (RLS: my own row); save_bank_expense dates the
    // expense from it. The fingerprint is a separate column, so the same
    // SMS is still recognised.
    if (spentAt != null) {
      await _db
          .from(_table)
          .update({'occurred_at': spentAt.toUtc().toIso8601String()})
          .eq('id', tx.id);
    }
    final id = await _db.rpc<String>(
      'save_bank_expense',
      params: {
        'p_tx_id': tx.id,
        'p_title': tx.title,
        'p_category_id': await _categories.idFor(category),
        'p_group_id': groupId,
      },
    );
    return id;
  });

  @override
  Future<void> merge(String txId, String expenseId) =>
      logErrors('BankRepository.merge', () async {
        await _db
            .from(_table)
            .update({'status': 'merged', 'expense_id': expenseId})
            .eq('id', txId);
      });

  @override
  Future<void> ignore(String txId) =>
      logErrors('BankRepository.ignore', () async {
        await _db.from(_table).update({'status': 'ignored'}).eq('id', txId);
      });
}

BankTransaction bankTransactionFromRow(Map<String, dynamic> row) =>
    BankTransaction(
      id: row['id'] as String,
      bank: row['bank_name'] as String,
      merchant: row['merchant_raw'] as String,
      amountKurus: (row['amount_kurus'] as num).toInt(),
      occurredAt: DateTime.parse(row['occurred_at'] as String).toLocal(),
      kind: BankTxKind.fromDb(row['kind'] as String?),
    );
