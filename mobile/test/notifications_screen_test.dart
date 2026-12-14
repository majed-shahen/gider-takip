import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/groups/presentation/groups_screen.dart';
import 'package:mobile/features/notifications/data/notification_center.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  const text = 'Ahmet onayını bekliyor: TEST Su';

  Badge bellBadge(WidgetTester tester) => tester.widget<Badge>(
    find.ancestor(
      of: find.byTooltip('Bildirimler'),
      matching: find.byType(Badge),
    ),
  );

  testWidgets('bell badge → Bildirimler (bold, marks seen) → deep link', (
    tester,
  ) async {
    final fake = FakeBackend();
    fake.notificationCenter.rows.add(
      ServerNotification(
        kind: 'approval_pending',
        at: DateTime.now().subtract(const Duration(minutes: 1)),
        groupId: 'group-kuzeykent',
        otherId: 'user-ahmet',
        label: 'TEST Su',
        amountKurus: 2500,
        expenseId: 'e9',
      ),
    );
    await pumpApp(tester, backend: fake);
    expect(bellBadge(tester).isLabelVisible, isTrue);

    await tester.tap(find.byTooltip('Bildirimler'));
    await tester.pumpAndSettle();
    expect(find.text('Bugün'), findsOneWidget);
    final row = tester.widget<Text>(find.text(text));
    expect(row.style?.fontWeight, FontWeight.w700);
    expect(fake.notificationCenter.markSeenCalls, 1);

    // Everything is read now: back on Home the badge is gone.
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(bellBadge(tester).isLabelVisible, isFalse);

    // The row opens Ortak Ev at the approval.
    await tester.tap(find.byTooltip('Bildirimler'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text(text)).style?.fontWeight,
      isNot(FontWeight.w700),
    );
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
    final groups = tester.widget<GroupsScreen>(find.byType(GroupsScreen));
    expect(groups.highlightApproval, 'expense:e9');
  });
}
