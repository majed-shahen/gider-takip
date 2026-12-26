import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/approval.dart';
import '../data/group.dart';
import '../data/ledger.dart';
import '../data/groups_repository.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/l10n/l10n.dart';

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
    currentL10n.inviteShareText(group.name, group.inviteCode);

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
    // Reloads when the month changes ("Bu ay" totals start again).
    final month = ref.watch(currentMonthProvider);
    return _repo.fetchMyGroups(session.$1, monthStart: month);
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

  /// Leaves [groupId]. Refused here already while my balance isn't 0 (the
  /// database refuses it too, from migration 0011 on).
  Future<void> leave(String groupId) async {
    final me = ref.read(authProvider)?.id;
    final details = _find(groupId);
    if (me == null || details == null) return;
    if (details.netOf(me) != 0) {
      throw const SettleBeforeLeaving();
    }
    await _repo.leaveGroup(groupId);
    await _reload();
  }

  /// The owner removes [userId] from [groupId].
  Future<void> removeMember(String groupId, String userId) async {
    await _repo.removeMember(groupId, userId);
    await _reload();
  }

  GroupDetails? _find(String groupId) {
    for (final g in state.value ?? const <GroupDetails>[]) {
      if (g.group.id == groupId) return g;
    }
    return null;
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

/// Hesap defteri (task 42): what each other member owes me (+) or I owe
/// them (−) in a group. Reloads with the groups (a new expense, a ✓).
final pairBalancesProvider = FutureProvider.autoDispose
    .family<Map<String, int>, String>((ref, groupId) {
      ref.watch(myGroupsProvider);
      return ref.read(groupsRepositoryProvider).fetchPairBalances(groupId);
    });

/// The two people of one Hesap defteri.
typedef LedgerKey = ({String groupId, String otherId});

/// The lines between me and [LedgerKey.otherId]. Reloads with the groups.
final ledgerProvider = FutureProvider.autoDispose
    .family<List<LedgerLine>, LedgerKey>((ref, key) {
      ref.watch(myGroupsProvider);
      return ref
          .read(groupsRepositoryProvider)
          .fetchLedger(key.groupId, key.otherId);
    });

/// ✓ on [line]. The groups reload, and with them the balances and the
/// ledger. Throws if it couldn't be saved.
Future<void> setLedgerLinePaid(
  WidgetRef ref,
  LedgerKey key,
  LedgerLine line, {
  required bool paid,
}) async {
  await ref
      .read(groupsRepositoryProvider)
      .setLinePaid(
        groupId: key.groupId,
        otherId: key.otherId,
        lineKey: line.key,
        paid: paid,
      );
  ref.invalidate(myGroupsProvider);
}

/// Saves (or, with [delete], removes) a manual line, then reloads.
Future<void> saveLedgerEntry(
  WidgetRef ref,
  LedgerKey key, {
  String? id,
  required bool iAmCreditor,
  required int amountKurus,
  required String note,
  required DateTime date,
}) async {
  await ref
      .read(groupsRepositoryProvider)
      .saveLedgerEntry(
        id: id,
        groupId: key.groupId,
        otherId: key.otherId,
        iAmCreditor: iAmCreditor,
        amountKurus: amountKurus,
        note: note,
        date: date,
      );
  ref.invalidate(myGroupsProvider);
}

Future<void> deleteLedgerEntry(WidgetRef ref, String id) async {
  await ref.read(groupsRepositoryProvider).deleteLedgerEntry(id);
  ref.invalidate(myGroupsProvider);
}

/// Task 44b: what waits for my answer and what I entered that waits for
/// (or was rejected by) someone else. Reloads with the groups.
final approvalsProvider = FutureProvider<List<ApprovalItem>>((ref) async {
  final session = ref.watch(userSessionProvider);
  if (session == null) return const [];
  ref.watch(myGroupsProvider);
  return ref.read(groupsRepositoryProvider).fetchApprovals();
});

/// How many wait for my Onayla / Reddet: the badge on the Ortak Ev tab.
/// 0 while loading or after an error.
final pendingApprovalCountProvider = Provider<int>(
  (ref) =>
      ref
          .watch(approvalsProvider)
          .value
          ?.where((a) => a.isMineToAnswer)
          .length ??
      0,
);

/// Onayla / Reddet on [item], then reload what it changes: balances,
/// the ledger, my expenses (Home, Bütçe, Rapor) and the list itself.
Future<void> respondToApproval(
  WidgetRef ref,
  ApprovalItem item, {
  required bool approve,
  String? reason,
}) async {
  await ref
      .read(groupsRepositoryProvider)
      .respondApproval(
        kind: item.kind,
        id: item.id,
        approve: approve,
        reason: reason,
      );
  ref.invalidate(myGroupsProvider);
  ref.invalidate(expensesProvider);
}

/// "Tekrar gönder" on a rejected expense I entered.
Future<void> resubmitRejectedExpense(WidgetRef ref, ApprovalItem item) async {
  await ref.read(groupsRepositoryProvider).resubmitExpense(item.id);
  ref.invalidate(myGroupsProvider);
}
