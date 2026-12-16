import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/utils/debug_log.dart';
import 'approval.dart';
import 'group.dart';
import 'ledger.dart';

/// Reads and changes the signed-in user's groups. The app uses
/// [SupabaseGroupsRepository]; tests use a fake. Methods throw on error.
abstract class GroupsRepository {
  /// The groups [userId] is a current member of, with members, balances and
  /// this month's spending ([monthStart] = the 1st, 00:00 local time).
  Future<List<GroupDetails>> fetchMyGroups(
    String userId, {
    required DateTime monthStart,
  });

  /// Creates a group with the caller as owner (create_group). Returns its id.
  Future<String> createGroup(String name);

  /// Joins with an invite code (join_group). Returns the group id; joining a
  /// group you are already in changes nothing and returns its id too.
  Future<String> joinGroup(String inviteCode);

  /// Hesap defteri (task 42, 0022): what each other member of [groupId]
  /// owes me (+) or I owe them (−), by user id (my_pair_balances).
  Future<Map<String, int>> fetchPairBalances(String groupId);

  /// Every line between me and [otherId] in [groupId] (group_ledger).
  Future<List<LedgerLine>> fetchLedger(String groupId, String otherId);

  /// ✓ on a line; only the person who is owed (set_line_paid).
  Future<void> setLinePaid({
    required String groupId,
    required String otherId,
    required String lineKey,
    required bool paid,
  });

  /// "+ Satır ekle" (new when [id] is null) or an edit of my unpaid manual
  /// line (save_ledger_entry). Returns its id.
  Future<String> saveLedgerEntry({
    String? id,
    required String groupId,
    required String otherId,
    required bool iAmCreditor,
    required int amountKurus,
    required String note,
    required DateTime date,
  });

  /// Deletes my unpaid manual line (delete_ledger_entry).
  Future<void> deleteLedgerEntry(String id);

  /// Task 44b (0024): what waits for my answer, and what I entered that
  /// waits for (or was rejected by) someone else (my_approvals).
  Future<List<ApprovalItem>> fetchApprovals();

  /// Onayla / Reddet on my own part (respond_approval). [reason] only with
  /// a rejection; empty = none.
  Future<void> respondApproval({
    required ApprovalKind kind,
    required String id,
    required bool approve,
    String? reason,
  });

  /// "Tekrar gönder": a rejected expense I entered waits again
  /// (resubmit_expense).
  Future<void> resubmitExpense(String expenseId);

  /// The caller leaves the group (leave_group). From migration 0011 on the
  /// database refuses while their balance isn't 0 (settle_before_leaving).
  Future<void> leaveGroup(String groupId);

  /// The owner removes another current member (remove_member).
  Future<void> removeMember(String groupId, String userId);
}

class SupabaseGroupsRepository implements GroupsRepository {
  SupabaseGroupsRepository(this._db);

  final SupabaseClient _db;

  @override
  Future<List<GroupDetails>> fetchMyGroups(
    String userId, {
    required DateTime monthStart,
  }) => logErrors('GroupsRepository.fetchMyGroups', () async {
    // RLS: groups, balances and expenses of groups the caller is a current
    // member of. Four small reads, in parallel.
    final groups = _db
        .from('groups')
        .select('id, name, invite_code')
        .order('created_at');
    final members = _db.rpc('group_member_profiles');
    final balances = _db
        .from('group_balances')
        .select('group_id, user_id, paid_kurus, owed_kurus, net_kurus');
    final monthExpenses = _db
        .from('expenses')
        .select(
          'group_id, user_id, amount_kurus, expense_shares(user_id, share_kurus)',
        )
        .not('group_id', 'is', null)
        // Task 44b: only approved parts count (0024).
        .eq('approval', 'approved')
        .eq('expense_shares.approval', 'approved')
        .gte('spent_at', monthStart.toUtc().toIso8601String());
    final results = await Future.wait<Object?>([
      groups,
      members,
      balances,
      monthExpenses,
    ]);
    List<Map<String, dynamic>> rows(Object? value) =>
        (value as List).cast<Map<String, dynamic>>();
    return groupDetailsFromRows(
      groups: rows(results[0]),
      members: rows(results[1]),
      balances: rows(results[2]),
      monthExpenses: rows(results[3]),
    );
  });

  @override
  Future<String> createGroup(String name) => logErrors(
    'GroupsRepository.createGroup',
    () async =>
        await _db.rpc('create_group', params: {'p_name': name}) as String,
  );

  @override
  Future<Map<String, int>> fetchPairBalances(String groupId) =>
      logErrors('GroupsRepository.fetchPairBalances', () async {
        final rows = await _db.rpc(
          'my_pair_balances',
          params: {'p_group_id': groupId},
        );
        return {
          for (final r in (rows as List).cast<Map<String, dynamic>>())
            r['user_id'] as String: r['balance_kurus'] as int,
        };
      });

  @override
  Future<List<LedgerLine>> fetchLedger(String groupId, String otherId) =>
      logErrors('GroupsRepository.fetchLedger', () async {
        final rows = await _db.rpc(
          'group_ledger',
          params: {'p_group_id': groupId, 'p_other': otherId},
        );
        return [
          for (final r in (rows as List).cast<Map<String, dynamic>>())
            ledgerLineFromRow(r),
        ];
      });

  @override
  Future<void> setLinePaid({
    required String groupId,
    required String otherId,
    required String lineKey,
    required bool paid,
  }) => logErrors(
    'GroupsRepository.setLinePaid',
    () => _db.rpc(
      'set_line_paid',
      params: {
        'p_group_id': groupId,
        'p_other': otherId,
        'p_line_key': lineKey,
        'p_paid': paid,
      },
    ),
  );

  @override
  Future<String> saveLedgerEntry({
    String? id,
    required String groupId,
    required String otherId,
    required bool iAmCreditor,
    required int amountKurus,
    required String note,
    required DateTime date,
  }) => logErrors(
    'GroupsRepository.saveLedgerEntry',
    () async => await _db.rpc(
      'save_ledger_entry',
      params: {
        'p_id': id,
        'p_group_id': groupId,
        'p_other': otherId,
        'p_i_am_creditor': iAmCreditor,
        'p_amount_kurus': amountKurus,
        'p_note': note,
        // A plain date ("2026-12-13"), no time zone.
        'p_entry_date':
            '${date.year}-${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}',
      },
    ) as String,
  );

  @override
  Future<void> deleteLedgerEntry(String id) => logErrors(
    'GroupsRepository.deleteLedgerEntry',
    () => _db.rpc('delete_ledger_entry', params: {'p_id': id}),
  );

  @override
  Future<List<ApprovalItem>> fetchApprovals() =>
      logErrors('GroupsRepository.fetchApprovals', () async {
        final rows = await _db.rpc('my_approvals');
        return [
          for (final r in (rows as List).cast<Map<String, dynamic>>())
            approvalFromRow(r),
        ];
      });

  @override
  Future<void> respondApproval({
    required ApprovalKind kind,
    required String id,
    required bool approve,
    String? reason,
  }) => logErrors(
    'GroupsRepository.respondApproval',
    () => _db.rpc(
      'respond_approval',
      params: {
        'p_kind': kind.name,
        'p_id': id,
        'p_approve': approve,
        'p_reason': approve ? null : reason?.trim(),
      },
    ),
  );

  @override
  Future<void> resubmitExpense(String expenseId) => logErrors(
    'GroupsRepository.resubmitExpense',
    () => _db.rpc('resubmit_expense', params: {'p_id': expenseId}),
  );

  @override
  Future<void> leaveGroup(String groupId) => logErrors(
    'GroupsRepository.leaveGroup',
    () => _db.rpc('leave_group', params: {'p_group_id': groupId}),
  );

  @override
  Future<void> removeMember(String groupId, String userId) => logErrors(
    'GroupsRepository.removeMember',
    () => _db.rpc(
      'remove_member',
      params: {'p_group_id': groupId, 'p_user_id': userId},
    ),
  );

  @override
  Future<String> joinGroup(String inviteCode) => logErrors(
    'GroupsRepository.joinGroup',
    () async =>
        await _db.rpc('join_group', params: {'p_invite_code': inviteCode})
            as String,
  );
}

/// Puts the four reads of [SupabaseGroupsRepository.fetchMyGroups] together,
/// one [GroupDetails] per group (in the order of [groups]).
List<GroupDetails> groupDetailsFromRows({
  required List<Map<String, dynamic>> groups,
  required List<Map<String, dynamic>> members,
  required List<Map<String, dynamic>> balances,
  required List<Map<String, dynamic>> monthExpenses,
}) {
  return [
    for (final g in groups)
      GroupDetails(
        group: Group(
          id: g['id'] as String,
          name: g['name'] as String,
          inviteCode: g['invite_code'] as String,
        ),
        members: [
          for (final m in members)
            if (m['group_id'] == g['id'])
              GroupMember(
                userId: m['user_id'] as String,
                displayName: m['display_name'] as String,
                isOwner: m['role'] == 'owner',
                // Returned from migration 0011 on (former members).
                leftAt: m['left_at'] == null
                    ? null
                    : DateTime.parse(m['left_at'] as String).toLocal(),
              ),
        ],
        balances: [
          for (final b in balances)
            if (b['group_id'] == g['id'])
              MemberBalance(
                userId: b['user_id'] as String,
                // bigint arrives as a JSON integer → Dart int.
                paidKurus: b['paid_kurus'] as int,
                owedKurus: b['owed_kurus'] as int,
                netKurus: b['net_kurus'] as int,
              ),
        ],
        monthPaidKurus: _paidByUser(monthExpenses, g['id'] as String),
        monthOwedKurus: _owedByUser(monthExpenses, g['id'] as String),
      ),
  ];
}

/// Sum of the embedded `expense_shares(user_id, share_kurus)` of
/// [expenses] of [groupId], per member.
Map<String, int> _owedByUser(
  List<Map<String, dynamic>> expenses,
  String groupId,
) {
  final owed = <String, int>{};
  for (final e in expenses) {
    if (e['group_id'] != groupId) continue;
    for (final s in e['expense_shares'] as List<dynamic>? ?? const []) {
      final share = s as Map<String, dynamic>;
      final userId = share['user_id'] as String;
      owed[userId] = (owed[userId] ?? 0) + (share['share_kurus'] as int);
    }
  }
  return owed;
}

/// Sum of [expenses] (rows with group_id, user_id, amount_kurus) of
/// [groupId], per payer.
Map<String, int> _paidByUser(
  List<Map<String, dynamic>> expenses,
  String groupId,
) {
  final paid = <String, int>{};
  for (final e in expenses) {
    if (e['group_id'] != groupId) continue;
    final userId = e['user_id'] as String;
    paid[userId] = (paid[userId] ?? 0) + (e['amount_kurus'] as int);
  }
  return paid;
}

/// The function error code in [error] (e.g. 'invalid_invite_code'), from a
/// `raise exception` in the group functions; null for anything else.
String? groupErrorCode(Object error) {
  if (error is! PostgrestException) return null;
  final code = error.message.trim();
  return const {
        'invalid_invite_code',
        'group_name_required',
        'not_signed_in',
        'not_a_member',
        'settle_before_leaving',
        'only_owner_can_remove',
        'only_payer_can_undo',
        'only_owner_edits_recurring',
        // Task 44b (0024).
        'pending_approvals_before_leaving',
        'line_not_approved',
        'nothing_to_approve',
        'nothing_to_resubmit',
        'entry_not_found',
        'reason_too_long',
      }.contains(code)
      ? code
      : null;
}

/// Task 44b: leaving (or "Her şeyi sıfırla") is refused while something in
/// the group waits for approval.
const pendingApprovalsMessage =
    'Onay bekleyen kayıtlar var. Önce onları tamamla.';

/// Leaving is refused while your balance in the group isn't ₺0.
const settleBeforeLeavingMessage =
    'Önce hesaplaş: ayrılmak için bakiyen ₺0 olmalı.';

/// Thrown by the app itself when leaving while the balance isn't ₺0 (so it
/// doesn't depend on the database check, which comes with migration 0011).
class SettleBeforeLeaving implements Exception {
  const SettleBeforeLeaving();

  @override
  String toString() => settleBeforeLeavingMessage;
}

/// Turkish message for a failed group action.
String groupErrorMessage(Object error) => error is SettleBeforeLeaving
    ? settleBeforeLeavingMessage
    : switch (groupErrorCode(error)) {
        'invalid_invite_code' =>
          'Bu kodla açık bir grup bulunamadı. Kodu kontrol et.',
        'group_name_required' => 'Grup adını yaz.',
        'not_signed_in' => 'Oturumun sona erdi. Tekrar giriş yap.',
        'not_a_member' => 'Bu kişi artık grubun üyesi değil.',
        'settle_before_leaving' => settleBeforeLeavingMessage,
        'only_owner_can_remove' =>
          'Üyeleri yalnızca grup kurucusu çıkarabilir.',
        'only_payer_can_undo' => 'Bu faturayı yalnızca ödeyen geri alabilir.',
        // Hesap defteri (0022).
        'not_creditor' => 'Bu satırı yalnızca alacaklı olan işaretleyebilir.',
        'line_paid' => 'Ödenmiş satır değiştirilemez.',
        'not_entry_creator' => 'Bu satırı yalnızca ekleyen değiştirebilir.',
        'member_not_in_group' => 'Bu kişi artık grubun üyesi değil.',
        // Onay (0024).
        'pending_approvals_before_leaving' => pendingApprovalsMessage,
        'line_not_approved' => 'Onaylanmamış satır ödendi işaretlenemez.',
        'nothing_to_approve' => 'Bu kayıt artık onay beklemiyor.',
        'nothing_to_resubmit' => 'Bu kayıt zaten onay bekliyor.',
        'entry_not_found' => 'Bu kayıt artık yok.',
        'reason_too_long' => 'Neden en fazla 200 karakter olabilir.',
        'only_owner_edits_recurring' =>
          'Ortak tekrarlanan gideri yalnızca grup kurucusu değiştirebilir; '
              'ödeyen de grupta olmalı.',
        _ => saveErrorMessageFor(error),
      };
