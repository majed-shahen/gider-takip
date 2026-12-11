import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/utils/debug_log.dart';
import 'group.dart';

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
        .select('group_id, user_id, amount_kurus')
        .not('group_id', 'is', null)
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
      ),
  ];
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
      }.contains(code)
      ? code
      : null;
}

/// Turkish message for a failed group action.
String groupErrorMessage(Object error) => switch (groupErrorCode(error)) {
  'invalid_invite_code' =>
    'Bu kodla açık bir grup bulunamadı. Kodu kontrol et.',
  'group_name_required' => 'Grup adını yaz.',
  'not_signed_in' => 'Oturumun kapanmış. Tekrar giriş yap.',
  'not_a_member' => 'Artık bu grubun üyesi değilsin.',
  _ => saveErrorMessageFor(error),
};
