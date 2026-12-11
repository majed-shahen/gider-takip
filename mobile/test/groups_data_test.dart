import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/features/groups/data/group.dart';
import 'package:mobile/features/groups/data/groups_repository.dart';
import 'package:mobile/features/groups/presentation/widgets/join_group_sheet.dart';

void main() {
  group('groupDetailsFromRows (the four reads → GroupDetails)', () {
    final details = groupDetailsFromRows(
      groups: [
        {'id': 'g1', 'name': 'Kuzeykent Evi', 'invite_code': 'K7M2QX'},
        {'id': 'g2', 'name': 'Yurt', 'invite_code': 'D4RT9P'},
      ],
      members: [
        {
          'group_id': 'g1',
          'user_id': 'u1',
          'display_name': 'Majed',
          'role': 'owner',
        },
        {
          'group_id': 'g1',
          'user_id': 'u2',
          'display_name': 'Ahmet',
          'role': 'member',
        },
        {
          'group_id': 'g2',
          'user_id': 'u1',
          'display_name': 'Majed',
          'role': 'member',
        },
        // From migration 0011 on: a former member, with left_at.
        {
          'group_id': 'g1',
          'user_id': 'u3',
          'display_name': 'Yusuf',
          'role': 'member',
          'left_at': '2026-11-20T10:00:00+00:00',
        },
      ],
      balances: [
        {
          'group_id': 'g1',
          'user_id': 'u1',
          'paid_kurus': 50000,
          'owed_kurus': 25000,
          'net_kurus': 25000,
        },
        {
          'group_id': 'g1',
          'user_id': 'u2',
          'paid_kurus': 0,
          'owed_kurus': 25000,
          'net_kurus': -25000,
        },
      ],
      monthExpenses: [
        {'group_id': 'g1', 'user_id': 'u1', 'amount_kurus': 30000},
        {'group_id': 'g1', 'user_id': 'u1', 'amount_kurus': 20000},
        {'group_id': 'g1', 'user_id': 'u2', 'amount_kurus': 4500},
      ],
    );

    test('one entry per group, in order', () {
      expect(
        [for (final d in details) d.group.name],
        ['Kuzeykent Evi', 'Yurt'],
      );
      expect(details[0].group.inviteCode, 'K7M2QX');
    });

    test('members with their role; former members are not current', () {
      final g1 = details[0];
      expect(
        [for (final m in g1.members) m.displayName],
        ['Majed', 'Ahmet', 'Yusuf'],
      );
      expect(g1.members[0].isOwner, isTrue);
      expect(g1.members[1].isOwner, isFalse);
      expect(
        [for (final m in g1.currentMembers) m.displayName],
        ['Majed', 'Ahmet'],
      );
      expect(g1.members[2].leftAt, DateTime.utc(2026, 11, 20, 10).toLocal());
    });

    test('balances and this month per payer', () {
      final g1 = details[0];
      expect(g1.netOf('u1'), 25000);
      expect(g1.netOf('u2'), -25000);
      expect(g1.netOf('nobody'), 0);
      expect(g1.monthPaidKurus, {'u1': 50000, 'u2': 4500});
      expect(g1.monthTotalKurus, 54500);
      // A group without rows yet.
      expect(details[1].balances, isEmpty);
      expect(details[1].monthTotalKurus, 0);
    });
  });

  test('totalBalances adds owed-to-me and I-owe over all groups', () {
    GroupDetails g(String id, Map<String, int> nets) => GroupDetails(
      group: Group(id: id, name: id, inviteCode: 'AAAAAA'),
      members: const [],
      balances: [
        for (final e in nets.entries)
          MemberBalance(
            userId: e.key,
            paidKurus: 0,
            owedKurus: 0,
            netKurus: e.value,
          ),
      ],
      monthPaidKurus: const {},
    );
    final totals = totalBalances([
      g('a', {'me': 41500, 'x': -41500}),
      g('b', {'me': -12000, 'y': 12000}),
      g('c', {'me': 3000, 'z': -3000}),
      g('d', {'z': 0}),
    ], 'me');
    expect(totals.owedToMe, 44500);
    expect(totals.iOwe, 12000);
  });

  group('invite codes', () {
    test('normalizeInviteCode keeps only code characters, upper case', () {
      expect(normalizeInviteCode(' k7m 2qx '), 'K7M2QX');
      // 0/O/1/I never appear in a code.
      expect(normalizeInviteCode('O0I1ab'), 'AB');
      expect(normalizeInviteCode(''), '');
    });

    test('the field formatter caps the code at 6 characters', () {
      const formatter = InviteCodeFormatter();
      final value = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'k7m2qxzz'),
      );
      expect(value.text, 'K7M2QX');
      expect(value.selection.baseOffset, 6);
    });
  });

  group('groupErrorMessage', () {
    test('known function errors get a Turkish message', () {
      expect(
        groupErrorMessage(
          const PostgrestException(message: 'invalid_invite_code'),
        ),
        'Bu kodla açık bir grup bulunamadı. Kodu kontrol et.',
      );
      expect(
        groupErrorMessage(
          const PostgrestException(message: 'group_name_required'),
        ),
        'Grup adını yaz.',
      );
    });

    test('anything else: the usual save message', () {
      expect(
        groupErrorMessage(const PostgrestException(message: 'boom')),
        saveErrorMessage,
      );
      expect(
        groupErrorMessage(const SocketExceptionLike()),
        networkErrorMessage,
      );
    });
  });
}

/// Looks like a lost connection to isNetworkError (by its text).
class SocketExceptionLike implements Exception {
  const SocketExceptionLike();

  @override
  String toString() => 'SocketException: Failed host lookup';
}
