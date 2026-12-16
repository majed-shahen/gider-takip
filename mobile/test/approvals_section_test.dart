import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/groups/data/approval.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

/// Task 44b: "Onay bekleyenler" on Ortak Ev and the badge on its tab.
void main() {
  ApprovalItem item({
    String id = 'e1',
    ApprovalDirection direction = ApprovalDirection.incoming,
    ApprovalState state = ApprovalState.pending,
    String? reason,
  }) => ApprovalItem(
    direction: direction,
    kind: ApprovalKind.expense,
    id: id,
    groupId: 'group-kuzeykent',
    otherId: 'user-ahmet',
    label: 'BİM',
    amountKurus: 4250,
    iOwe: true,
    state: state,
    date: DateTime(2026, 12, 12),
    rejectReason: reason,
  );

  Future<FakeBackend> open(
    WidgetTester tester,
    List<ApprovalItem> items,
  ) async {
    final backend = FakeBackend();
    backend.groups.approvals[testUserId] = [...items];
    await pumpApp(tester, backend: backend);
    return backend;
  }

  Future<void> openOrtakEv(WidgetTester tester) async {
    await tester.tap(find.text('Ortak Ev').last);
    await tester.pumpAndSettle();
  }

  testWidgets('the tab shows how many wait; Onayla answers', (tester) async {
    final backend = await open(tester, [item(), item(id: 'e2')]);
    // The badge on the Ortak Ev tab.
    expect(find.text('2'), findsOneWidget);
    await openOrtakEv(tester);

    expect(find.text('Onay bekleyenler'), findsOneWidget);
    expect(find.text('Ahmet ekledi · BİM'), findsNWidgets(2));
    expect(find.text('Payın ₺42,50'), findsNWidgets(2));

    await tester.tap(find.text('Onayla').first);
    await tester.pumpAndSettle();
    expect(backend.groups.responses.single.approve, isTrue);
    expect(find.text('Ahmet ekledi · BİM'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('Reddet asks for an optional reason', (tester) async {
    final backend = await open(tester, [item()]);
    await openOrtakEv(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Reddet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tutar yanlış');
    await tester.tap(find.widgetWithText(FilledButton, 'Reddet'));
    await tester.pumpAndSettle();

    final response = backend.groups.responses.single;
    expect(response.approve, isFalse);
    expect(response.reason, 'tutar yanlış');
    expect(find.text('Onay bekleyenler'), findsNothing);
  });

  testWidgets('what I entered and was rejected: reason and Tekrar gönder', (
    tester,
  ) async {
    final backend = await open(tester, [
      item(
        direction: ApprovalDirection.outgoing,
        state: ApprovalState.rejected,
        reason: 'ben almadım',
      ),
    ]);
    await openOrtakEv(tester);

    expect(find.text('Reddedilenler'), findsOneWidget);
    expect(find.text('Ahmet reddetti · BİM'), findsOneWidget);
    expect(find.text('Neden: ben almadım'), findsOneWidget);
    await tester.tap(find.text('Tekrar gönder'));
    await tester.pumpAndSettle();
    expect(backend.groups.resubmitted, ['e1']);
    expect(find.text('Reddedilenler'), findsNothing);
  });
}
