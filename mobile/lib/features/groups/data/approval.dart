/// Task 44b: an entry someone else creates about me counts only after I
/// approve it (0024). The state of one part: an expense share, a payer's
/// consent, or a manual ledger line.
enum ApprovalState {
  approved,
  pending,
  rejected;

  /// 'approved' / 'pending' / 'rejected' from the database; anything else
  /// (an old row, a missing column) counts as approved.
  static ApprovalState fromName(String? name) =>
      values.asNameMap()[name] ?? ApprovalState.approved;
}

/// Mine to answer, or entered by me and waiting for someone else.
enum ApprovalDirection { incoming, outgoing }

/// What the part belongs to: a group expense (a receipt too) or a manual
/// line of the Hesap defteri.
enum ApprovalKind { expense, ledger }

/// A row of my_approvals (0024).
class ApprovalItem {
  const ApprovalItem({
    required this.direction,
    required this.kind,
    required this.id,
    required this.groupId,
    required this.otherId,
    required this.label,
    required this.amountKurus,
    required this.iOwe,
    required this.state,
    required this.date,
    this.receiptId,
    this.rejectReason,
    this.billId,
  });

  final ApprovalDirection direction;
  final ApprovalKind kind;

  /// The expense id or the ledger entry id.
  final String id;
  final String groupId;

  /// Incoming: who entered it. Outgoing: whose part it is.
  final String? otherId;

  /// The expense title (merchant) or the line's note (may be empty).
  final String label;

  /// The share / line amount; the whole amount for a payer's consent.
  final int amountKurus;

  /// The part is a debt of mine (a share, or a line where I owe).
  final bool iOwe;
  final ApprovalState state;
  final DateTime date;

  /// A receipt's id: tapping opens its items.
  final String? receiptId;
  final String? rejectReason;

  /// The bill this expense paid (0027), else null.
  final String? billId;

  /// A bill I paid whose expense waits for, or was rejected by, someone
  /// else: I can undo the payment (task 50).
  bool get isUndoableBill =>
      billId != null &&
      direction == ApprovalDirection.outgoing &&
      kind == ApprovalKind.expense &&
      state != ApprovalState.approved;

  /// Waiting for my Onayla / Reddet.
  bool get isMineToAnswer =>
      direction == ApprovalDirection.incoming && state == ApprovalState.pending;

  /// Something I entered that was rejected: I edit / resend or delete it.
  bool get isRejectedOutgoing =>
      direction == ApprovalDirection.outgoing &&
      state == ApprovalState.rejected;

  /// The same part in two reads (for "is this new?").
  String get key => '${kind.name}:$id';
}

/// A row of my_approvals.
ApprovalItem approvalFromRow(Map<String, dynamic> row) => ApprovalItem(
  direction: ApprovalDirection.values.byName(row['direction'] as String),
  kind: ApprovalKind.values.byName(row['kind'] as String),
  id: row['id'] as String,
  groupId: row['group_id'] as String,
  otherId: row['other_id'] as String?,
  label: row['label'] as String? ?? '',
  // bigint arrives as a JSON integer → Dart int.
  amountKurus: row['amount_kurus'] as int,
  iOwe: row['i_owe'] as bool? ?? false,
  state: ApprovalState.fromName(row['approval'] as String?),
  date: DateTime.parse(row['line_date'] as String).toLocal(),
  receiptId: row['receipt_id'] as String?,
  rejectReason: row['reject_reason'] as String?,
  billId: row['bill_id'] as String?,
);

/// The bills whose payment I can undo: see [ApprovalItem.isUndoableBill].
Set<String> undoableBillIds(Iterable<ApprovalItem> items) => {
  for (final i in items)
    if (i.isUndoableBill) i.billId!,
};

/// The keys of the parts waiting for my answer that weren't in [shown]
/// (the last notification). Empty: nothing new to notify about.
Set<String> newPendingKeys(Iterable<ApprovalItem> items, Set<String> shown) => {
  for (final i in items)
    if (i.isMineToAnswer && !shown.contains(i.key)) i.key,
};
