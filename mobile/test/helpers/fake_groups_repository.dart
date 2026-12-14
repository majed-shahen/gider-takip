import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:mobile/features/groups/data/approval.dart';
import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/groups/data/groups_repository.dart';
import 'package:mobile/features/groups/data/ledger.dart';

import 'fake_data_repositories.dart' show FakeCalls;

/// One group in [FakeGroupsRepository]; tests may change it directly.
class FakeGroup {
  FakeGroup({
    required this.id,
    required this.name,
    required this.inviteCode,
    required List<GroupMember> members,
    Map<String, int>? nets,
    Map<String, int>? monthPaid,
    Map<String, int>? monthOwed,
    List<LedgerLine>? ledger,
  }) : members = List.of(members), // growable: joins add to it
       ledger = ledger ?? [],
       nets = nets ?? {},
       monthPaid = monthPaid ?? {},
       monthOwed = monthOwed ?? {};

  final String id;
  final String name;
  final String inviteCode;
  final List<GroupMember> members;

  /// user id → net balance (group_balances.net_kurus).
  final Map<String, int> nets;

  /// user id → this month's paid group expenses.
  final Map<String, int> monthPaid;

  /// user id → this month's shares of group expenses.
  final Map<String, int> monthOwed;

  /// Hesap defteri lines between any two members (group_ledger, 0022).
  /// Tests keep them consistent with [nets].
  final List<LedgerLine> ledger;

  bool hasCurrent(String userId) =>
      members.any((m) => m.userId == userId && m.isCurrent);

  GroupDetails get details => GroupDetails(
    group: Group(id: id, name: name, inviteCode: inviteCode),
    members: List.of(members),
    balances: [
      for (final m in members)
        MemberBalance(
          userId: m.userId,
          paidKurus: monthPaid[m.userId] ?? 0,
          owedKurus: (monthPaid[m.userId] ?? 0) - (nets[m.userId] ?? 0),
          netKurus: nets[m.userId] ?? 0,
        ),
    ],
    monthPaidKurus: Map.of(monthPaid),
    monthOwedKurus: Map.of(monthOwed),
  );
}

/// Stand-in for public.groups and the group functions (create_group,
/// join_group, group_member_profiles, group_balances), in memory.
class FakeGroupsRepository with FakeCalls implements GroupsRepository {
  FakeGroupsRepository({
    required this.currentUserId,
    required this.displayName,
  });

  /// The signed-in user (auth.uid() in the database functions).
  final String? Function() currentUserId;

  /// A user's display name (profiles.display_name).
  final String Function(String userId) displayName;

  final groups = <FakeGroup>[];
  int _nextId = 1;

  /// Task 44b: my_approvals by user id.
  final approvals = <String, List<ApprovalItem>>{};

  /// respond_approval / resubmit_expense calls, in order.
  final responses =
      <({ApprovalKind kind, String id, bool approve, String? reason})>[];
  final resubmitted = <String>[];

  /// Invite codes handed out by [createGroup], in order.
  static const newCodes = ['P4YM2K', 'R8TV3N', 'W5XZ6H'];

  @override
  Future<List<GroupDetails>> fetchMyGroups(
    String userId, {
    required DateTime monthStart,
  }) async {
    await before();
    return [
      for (final g in groups)
        if (g.hasCurrent(userId)) g.details,
    ];
  }

  @override
  Future<String> createGroup(String name) async {
    await before();
    final userId = _caller();
    if (name.trim().isEmpty) {
      throw const PostgrestException(message: 'group_name_required');
    }
    final group = FakeGroup(
      id: 'group-new-${_nextId++}',
      name: name.trim(),
      inviteCode: newCodes[(_nextId - 2) % newCodes.length],
      members: [
        GroupMember(
          userId: userId,
          displayName: displayName(userId),
          isOwner: true,
        ),
      ],
    );
    groups.add(group);
    return group.id;
  }

  @override
  Future<String> joinGroup(String inviteCode) async {
    await before();
    final userId = _caller();
    final code = inviteCode.trim().toUpperCase();
    final group = groups.where((g) => g.inviteCode == code).firstOrNull;
    if (group == null) {
      throw const PostgrestException(message: 'invalid_invite_code');
    }
    if (!group.hasCurrent(userId)) {
      group.members
        ..removeWhere((m) => m.userId == userId)
        ..add(
          GroupMember(
            userId: userId,
            displayName: displayName(userId),
            isOwner: false,
          ),
        );
    }
    return group.id;
  }

  int _nextEntry = 1;

  List<LedgerLine> _between(FakeGroup g, String me, String other) => [
    for (final l in g.ledger)
      if ({l.creditorId, l.debtorId}.containsAll([me, other])) l,
  ];

  @override
  Future<Map<String, int>> fetchPairBalances(String groupId) async {
    await before();
    final me = _caller();
    final group = _group(groupId);
    return {
      for (final m in group.members)
        if (m.userId != me)
          m.userId: pairBalance(_between(group, me, m.userId), me),
    };
  }

  @override
  Future<List<LedgerLine>> fetchLedger(String groupId, String otherId) async {
    await before();
    return _between(_group(groupId), _caller(), otherId);
  }

  @override
  Future<void> setLinePaid({
    required String groupId,
    required String otherId,
    required String lineKey,
    required bool paid,
  }) async {
    await before();
    final me = _caller();
    final group = _group(groupId);
    final i = group.ledger.indexWhere((l) => l.key == lineKey);
    if (i < 0) throw const PostgrestException(message: 'line_not_found');
    final line = group.ledger[i];
    if (line.creditorId != me || line.kind == LedgerKind.payment) {
      throw const PostgrestException(message: 'not_creditor');
    }
    if (line.paid == paid) return;
    group.ledger[i] = line.copyWith(paid: paid);
    // Like a linked settlement in group_balances (debtor sent, I received).
    final amount = paid ? line.amountKurus : -line.amountKurus;
    group.nets[line.debtorId] = (group.nets[line.debtorId] ?? 0) + amount;
    group.nets[me] = (group.nets[me] ?? 0) - amount;
  }

  @override
  Future<String> saveLedgerEntry({
    String? id,
    required String groupId,
    required String otherId,
    required bool iAmCreditor,
    required int amountKurus,
    required String note,
    required DateTime date,
  }) async {
    await before();
    final me = _caller();
    final group = _group(groupId);
    var key = 'm:entry-${_nextEntry++}';
    if (id != null) {
      final old = group.ledger.firstWhere((l) => l.entryId == id);
      if (old.createdBy != me) {
        throw const PostgrestException(message: 'not_entry_creator');
      }
      if (old.paid) throw const PostgrestException(message: 'line_paid');
      _removeEntry(group, old);
      key = old.key;
    }
    final line = LedgerLine(
      key: key,
      kind: LedgerKind.manual,
      date: date,
      label: note.trim(),
      amountKurus: amountKurus,
      creditorId: iAmCreditor ? me : otherId,
      debtorId: iAmCreditor ? otherId : me,
      paid: false,
      entryId: key.substring(2),
      createdBy: me,
    );
    group.ledger.add(line);
    group.nets[line.creditorId] =
        (group.nets[line.creditorId] ?? 0) + amountKurus;
    group.nets[line.debtorId] = (group.nets[line.debtorId] ?? 0) - amountKurus;
    return line.entryId!;
  }

  @override
  Future<void> deleteLedgerEntry(String id) async {
    await before();
    final me = _caller();
    for (final group in groups) {
      for (final l in group.ledger) {
        if (l.entryId != id) continue;
        if (l.createdBy != me) {
          throw const PostgrestException(message: 'not_entry_creator');
        }
        if (l.paid) throw const PostgrestException(message: 'line_paid');
        _removeEntry(group, l);
        return;
      }
    }
    throw const PostgrestException(message: 'entry_not_found');
  }

  void _removeEntry(FakeGroup group, LedgerLine line) {
    group.ledger.remove(line);
    group.nets[line.creditorId] =
        (group.nets[line.creditorId] ?? 0) - line.amountKurus;
    group.nets[line.debtorId] =
        (group.nets[line.debtorId] ?? 0) + line.amountKurus;
  }

  @override
  Future<List<ApprovalItem>> fetchApprovals() async {
    await before();
    return [...?approvals[_caller()]];
  }

  @override
  Future<void> respondApproval({
    required ApprovalKind kind,
    required String id,
    required bool approve,
    String? reason,
  }) async {
    await before();
    final list = approvals[_caller()] ?? [];
    final i = list.indexWhere((a) => a.id == id && a.isMineToAnswer);
    if (i < 0) throw const PostgrestException(message: 'nothing_to_approve');
    list.removeAt(i);
    responses.add((kind: kind, id: id, approve: approve, reason: reason));
  }

  @override
  Future<void> resubmitExpense(String expenseId) async {
    await before();
    final list = approvals[_caller()] ?? [];
    final i = list.indexWhere((a) => a.id == expenseId && a.isRejectedOutgoing);
    if (i < 0) throw const PostgrestException(message: 'nothing_to_resubmit');
    list.removeAt(i);
    resubmitted.add(expenseId);
  }

  @override
  Future<void> leaveGroup(String groupId) async {
    await before();
    final userId = _caller();
    final group = _group(groupId);
    // Like leave_group (0003 + 0011).
    if ((group.nets[userId] ?? 0) != 0) {
      throw const PostgrestException(message: 'settle_before_leaving');
    }
    final wasOwner = group.members.any((m) => m.userId == userId && m.isOwner);
    _setLeft(group, userId);
    if (wasOwner) {
      final i = group.members.indexWhere((m) => m.isCurrent);
      if (i >= 0) {
        final m = group.members[i];
        group.members[i] = GroupMember(
          userId: m.userId,
          displayName: m.displayName,
          isOwner: true,
        );
      }
    }
  }

  @override
  Future<void> removeMember(String groupId, String userId) async {
    await before();
    final group = _group(groupId);
    final caller = _caller();
    if (!group.members.any((m) => m.userId == caller && m.isOwner)) {
      throw const PostgrestException(message: 'only_owner_can_remove');
    }
    _setLeft(group, userId);
  }

  FakeGroup _group(String id) => groups.firstWhere((g) => g.id == id);

  void _setLeft(FakeGroup group, String userId) {
    final i = group.members.indexWhere(
      (m) => m.userId == userId && m.isCurrent,
    );
    if (i < 0) throw const PostgrestException(message: 'not_a_member');
    final m = group.members[i];
    group.members[i] = GroupMember(
      userId: m.userId,
      displayName: m.displayName,
      isOwner: false,
      leftAt: DateTime.now(),
    );
  }

  String _caller() =>
      currentUserId() ??
      (throw const PostgrestException(message: 'not_signed_in'));
}
