import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/groups/data/groups_repository.dart';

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
  }) : members = List.of(members), // growable: joins add to it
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

  /// Settlements recorded by [addSettlement], in order.
  final settlements =
      <({String groupId, String from, String to, int amount})>[];

  @override
  Future<void> addSettlement({
    required String groupId,
    required String fromUserId,
    required String toUserId,
    required int amountKurus,
    required String createdBy,
  }) async {
    await before();
    final group = _group(groupId);
    settlements.add((
      groupId: groupId,
      from: fromUserId,
      to: toUserId,
      amount: amountKurus,
    ));
    // Like group_balances: sent counts +, received counts −.
    group.nets[fromUserId] = (group.nets[fromUserId] ?? 0) + amountKurus;
    group.nets[toUserId] = (group.nets[toUserId] ?? 0) - amountKurus;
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
