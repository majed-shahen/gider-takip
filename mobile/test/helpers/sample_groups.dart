import 'package:mobile/features/groups/data/group.dart';

import 'fake_groups_repository.dart';

/// Test data: the groups in docs/design/screens/Groups.dc.html, for the
/// test user [userId] ("Majed").
///
/// Kuzeykent Evi: Majed is owed ₺415 (Ahmet ₺275 + Yusuf ₺140), November
/// spending ₺10.940 (Majed ₺4.062, Ahmet ₺3.372, Yusuf ₺3.506).
/// Yurt · Oda 204: Majed owes Elif ₺120, spending ₺1.380.
/// Merkez Yurdu: Majed is not in it; join it with [sampleJoinCode].
List<FakeGroup> buildSampleGroups(String userId) => [
  FakeGroup(
    id: 'group-kuzeykent',
    name: 'Kuzeykent Evi',
    inviteCode: 'K7M2QX',
    members: [
      GroupMember(userId: userId, displayName: 'Majed', isOwner: true),
      const GroupMember(
        userId: 'user-ahmet',
        displayName: 'Ahmet',
        isOwner: false,
      ),
      const GroupMember(
        userId: 'user-yusuf',
        displayName: 'Yusuf',
        isOwner: false,
      ),
    ],
    nets: {userId: 41500, 'user-ahmet': -27500, 'user-yusuf': -14000},
    monthPaid: {userId: 406200, 'user-ahmet': 337200, 'user-yusuf': 350600},
    // ₺10.940 split equally, the leftover kuruş to the payers.
    monthOwed: {userId: 364667, 'user-ahmet': 364667, 'user-yusuf': 364666},
  ),
  FakeGroup(
    id: 'group-yurt',
    name: 'Yurt · Oda 204',
    inviteCode: 'D4RT9P',
    members: [
      const GroupMember(
        userId: 'user-elif',
        displayName: 'Elif',
        isOwner: true,
      ),
      GroupMember(userId: userId, displayName: 'Majed', isOwner: false),
    ],
    nets: {'user-elif': 12000, userId: -12000},
    monthPaid: {'user-elif': 78000, userId: 60000},
  ),
  FakeGroup(
    id: 'group-merkez',
    name: 'Merkez Yurdu',
    inviteCode: sampleJoinCode,
    members: const [
      GroupMember(userId: 'user-can', displayName: 'Can', isOwner: true),
    ],
  ),
];

/// Invite code of "Merkez Yurdu", which the test user is not in yet.
const sampleJoinCode = 'H3NB8W';
