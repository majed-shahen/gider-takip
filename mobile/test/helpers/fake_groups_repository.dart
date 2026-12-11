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
  }) : members = List.of(members), // growable: joins add to it
       nets = nets ?? {},
       monthPaid = monthPaid ?? {};

  final String id;
  final String name;
  final String inviteCode;
  final List<GroupMember> members;

  /// user id → net balance (group_balances.net_kurus).
  final Map<String, int> nets;

  /// user id → this month's paid group expenses.
  final Map<String, int> monthPaid;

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

  String _caller() =>
      currentUserId() ??
      (throw const PostgrestException(message: 'not_signed_in'));
}
