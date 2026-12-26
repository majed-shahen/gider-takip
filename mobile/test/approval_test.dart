import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:mobile/features/groups/data/approval.dart';
import 'package:mobile/features/groups/data/ledger.dart';
import 'package:mobile/features/profile/data/data_reset_repository.dart';

/// Task 44b: the approval rows (0024) and what the app does with them.
void main() {
  Map<String, dynamic> row({
    String direction = 'incoming',
    String kind = 'expense',
    String id = 'e1',
    String approval = 'pending',
  }) => {
    'direction': direction,
    'kind': kind,
    'id': id,
    'group_id': 'g',
    'other_id': 'u2',
    'label': 'BİM',
    'receipt_id': null,
    'amount_kurus': 1000,
    'i_owe': true,
    'approval': approval,
    'reject_reason': null,
    'line_date': '2026-12-13T09:00:00Z',
  };

  test('a my_approvals row', () {
    final item = approvalFromRow(row());
    expect(item.kind, ApprovalKind.expense);
    expect(item.amountKurus, 1000);
    expect(item.isMineToAnswer, isTrue);
    expect(item.isRejectedOutgoing, isFalse);
    final rejected = approvalFromRow(
      row(direction: 'outgoing', approval: 'rejected'),
    );
    expect(rejected.isMineToAnswer, isFalse);
    expect(rejected.isRejectedOutgoing, isTrue);
  });

  test('task 50: a bill I paid can be undone while not approved', () {
    Map<String, dynamic> bill(String direction, String approval) => {
      ...row(direction: direction, approval: approval),
      'bill_id': 'b1',
    };
    expect(approvalFromRow(bill('outgoing', 'rejected')).billId, 'b1');
    expect(approvalFromRow(row()).billId, isNull);
    expect(
      undoableBillIds([
        approvalFromRow(bill('outgoing', 'rejected')),
        approvalFromRow(bill('outgoing', 'pending')),
      ]),
      {'b1'},
    );
    // Someone else's bill waiting for me, or not a bill: nothing to undo.
    expect(
      undoableBillIds([
        approvalFromRow(bill('incoming', 'pending')),
        approvalFromRow(row(direction: 'outgoing', approval: 'rejected')),
      ]),
      isEmpty,
    );
  });

  test('notify only for parts not shown before', () {
    final items = [
      approvalFromRow(row(id: 'e1')),
      approvalFromRow(row(id: 'e2', kind: 'ledger')),
      // Mine, but not mine to answer.
      approvalFromRow(row(id: 'e3', direction: 'outgoing')),
    ];
    expect(newPendingKeys(items, {}), {'expense:e1', 'ledger:e2'});
    expect(newPendingKeys(items, {'expense:e1', 'ledger:e2'}), isEmpty);
    expect(newPendingKeys(items, {'expense:e1'}), {'ledger:e2'});
  });

  group('ledger lines', () {
    LedgerLine line(ApprovalState approval) => LedgerLine(
      key: 'm:1',
      kind: LedgerKind.manual,
      date: DateTime(2026, 12, 13),
      label: 'TEST',
      amountKurus: 500,
      creditorId: 'me',
      debtorId: 'u2',
      paid: false,
      approval: approval,
    );

    test('a pending or rejected line is listed but not counted', () {
      expect(pairBalance([line(ApprovalState.approved)], 'me'), 500);
      expect(pairBalance([line(ApprovalState.pending)], 'me'), 0);
      expect(pairBalance([line(ApprovalState.rejected)], 'me'), 0);
    });

    test('only an approved line can be ticked', () {
      expect(line(ApprovalState.approved).canTogglePaid('me'), isTrue);
      expect(line(ApprovalState.pending).canTogglePaid('me'), isFalse);
    });

    test('group_ledger rows: approval, and old rows count as approved', () {
      final base = {
        'line_key': 'm:1',
        'kind': 'manual',
        'line_date': '2026-12-13T09:00:00Z',
        'label': 'TEST',
        'amount_kurus': 500,
        'creditor_id': 'me',
        'debtor_id': 'u2',
        'paid': false,
      };
      final pending = ledgerLineFromRow({
        ...base,
        'approval': 'rejected',
        'reject_reason': 'yanlış',
      });
      expect(pending.approval, ApprovalState.rejected);
      expect(pending.rejectReason, 'yanlış');
      expect(ledgerLineFromRow(base).approval, ApprovalState.approved);
    });
  });

  test('reset refused for pending approvals names the group', () {
    final error = resetErrorFrom(
      const PostgrestException(
        message: 'pending_approvals_before_leaving',
        details: 'Kuzeykent Evi',
      ),
    );
    expect(error, isA<PendingApprovalsBeforeReset>());
    expect((error as PendingApprovalsBeforeReset).groupName, 'Kuzeykent Evi');
  });
}
