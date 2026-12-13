/// A shared house group (public.groups) the signed-in user belongs to.
class Group {
  const Group({required this.id, required this.name, required this.inviteCode});

  final String id;
  final String name;

  /// 6 characters, e.g. "K7M2QX" (generate_invite_code, 0003).
  final String inviteCode;
}

/// Someone in a group, from group_member_profiles (0003). Only the display
/// name is shared between members; the rest of a profile stays private.
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.displayName,
    required this.isOwner,
    this.leftAt,
  });

  final String userId;
  final String displayName;
  final bool isOwner;

  /// Set for a member who left (shown as "(ayrıldı)" when they still have a
  /// balance). Null = current member.
  final DateTime? leftAt;

  bool get isCurrent => leftAt == null;
}

/// One member's all-time balance in a group (the group_balances view).
class MemberBalance {
  const MemberBalance({
    required this.userId,
    required this.paidKurus,
    required this.owedKurus,
    required this.netKurus,
  });

  final String userId;

  /// What they paid for the group's expenses.
  final int paidKurus;

  /// Their shares of those expenses.
  final int owedKurus;

  /// paid − owed + settlements sent − received. Positive: others owe them
  /// ("Sana borçlu"); negative: they owe. A group's nets add up to 0.
  final int netKurus;
}

/// Everything the Ortak Ev screens show about one group.
class GroupDetails {
  const GroupDetails({
    required this.group,
    required this.members,
    required this.balances,
    required this.monthPaidKurus,
    this.monthOwedKurus = const {},
  });

  final Group group;

  /// Ordered by joining time (the owner usually first).
  final List<GroupMember> members;
  final List<MemberBalance> balances;

  /// This month's group expenses per payer (user id → kuruş), for
  /// "Kasım: ₺10.940" and "Kim ne kadar ödedi?".
  final Map<String, int> monthPaidKurus;

  /// This month's shares of the group expenses per member (user id →
  /// kuruş), for "Bu ay payı" on Üyeler (task 38: shares need not be
  /// equal any more).
  final Map<String, int> monthOwedKurus;

  List<GroupMember> get currentMembers => [
    for (final m in members)
      if (m.isCurrent) m,
  ];

  /// [userId] as a member (current or former), or null.
  GroupMember? memberOf(String? userId) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  /// Whether [userId] is a current member.
  bool isCurrentMember(String? userId) => memberOf(userId)?.isCurrent ?? false;

  /// Whether [userId] is the current owner (Kurucu).
  bool isOwnedBy(String? userId) {
    final m = memberOf(userId);
    return m != null && m.isCurrent && m.isOwner;
  }

  /// This month's shared spending of the whole group.
  int get monthTotalKurus => monthPaidKurus.values.fold(0, (a, b) => a + b);

  /// [userId]'s net balance (0 if they have none yet).
  int netOf(String userId) {
    for (final b in balances) {
      if (b.userId == userId) return b.netKurus;
    }
    return 0;
  }
}

/// "Sana borçlu" / "Senin borcun" on Ortak Ev: [userId]'s positive nets and
/// (the size of) the negative nets, added up over all groups.
({int owedToMe, int iOwe}) totalBalances(
  List<GroupDetails> groups,
  String userId,
) {
  var owedToMe = 0;
  var iOwe = 0;
  for (final g in groups) {
    final net = g.netOf(userId);
    if (net > 0) owedToMe += net;
    if (net < 0) iOwe -= net;
  }
  return (owedToMe: owedToMe, iOwe: iOwe);
}

/// Characters of an invite code (generate_invite_code, 0003): no 0/O, 1/I.
const inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const inviteCodeLength = 6;

/// The code as typed, cleaned like join_group does: upper case, spaces gone,
/// only characters that can appear in a code.
String normalizeInviteCode(String input) {
  final upper = input.toUpperCase();
  return [
    for (final c in upper.split(''))
      if (inviteCodeAlphabet.contains(c)) c,
  ].join();
}

/// The group with [groupId] among [groups], or null (not loaded, or a group
/// I'm no longer in).
GroupDetails? groupById(List<GroupDetails> groups, String? groupId) {
  for (final g in groups) {
    if (g.group.id == groupId) return g;
  }
  return null;
}
