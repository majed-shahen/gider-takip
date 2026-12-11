import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/providers/auth_provider.dart';
import '../data/group.dart';
import '../data/groups_repository.dart';

/// Where groups are stored. Tests override this.
final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => SupabaseGroupsRepository(Supabase.instance.client),
);

/// Opens the phone's share sheet with [text] (share_plus). Tests override it
/// to see what would be shared.
final shareTextProvider = Provider<Future<void> Function(String text)>(
  (ref) =>
      (text) async => SharePlus.instance.share(ShareParams(text: text)),
);

/// The message shared with an invite code.
String inviteShareText(Group group) =>
    "Payım'da ${group.name} grubuna katıl. Davet kodu: ${group.inviteCode}";

/// What joining with a code did.
enum JoinResult { joined, alreadyMember }

/// The signed-in user's groups (members, balances, this month's spending).
/// Create / join save first, then reload, so the list shows what the
/// database has. Methods throw if saving fails.
class MyGroupsNotifier extends AsyncNotifier<List<GroupDetails>> {
  GroupsRepository get _repo => ref.read(groupsRepositoryProvider);

  @override
  Future<List<GroupDetails>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    final now = DateTime.now();
    return _repo.fetchMyGroups(
      session.$1,
      monthStart: DateTime(now.year, now.month),
    );
  }

  /// Creates the group and returns it (with its invite code).
  Future<Group> create(String name) async {
    final id = await _repo.createGroup(name.trim());
    final groups = await _reload();
    return groups.firstWhere((g) => g.group.id == id).group;
  }

  /// Joins with [code] and returns the group.
  Future<(Group, JoinResult)> join(String code) async {
    final before = state.value ?? const [];
    final id = await _repo.joinGroup(normalizeInviteCode(code));
    final already = before.any((g) => g.group.id == id);
    final groups = await _reload();
    final group = groups.firstWhere((g) => g.group.id == id).group;
    return (group, already ? JoinResult.alreadyMember : JoinResult.joined);
  }

  Future<List<GroupDetails>> _reload() async {
    ref.invalidateSelf();
    return future;
  }
}

final myGroupsProvider =
    AsyncNotifierProvider<MyGroupsNotifier, List<GroupDetails>>(
      MyGroupsNotifier.new,
    );
