import 'approval.dart';
import '../../../core/l10n/l10n.dart';

/// Hesap defteri (task 42): the lines between me and one other member,
/// from group_ledger (0022). No debt simplification: every line is between
/// the one who paid (or lent) and one member.
enum LedgerKind { expense, manual, payment }

class LedgerLine {
  const LedgerLine({
    required this.key,
    required this.kind,
    required this.date,
    required this.label,
    required this.amountKurus,
    required this.creditorId,
    required this.debtorId,
    required this.paid,
    this.expenseId,
    this.part,
    this.receiptId,
    this.entryId,
    this.detail,
    this.createdBy,
    this.approval = ApprovalState.approved,
    this.rejectReason,
  });

  /// `e:<expense>:<part>`, `m:<entry>` or `p:<settlement>` (set_line_paid).
  final String key;
  final LedgerKind kind;
  final DateTime date;

  /// The expense title (merchant, "Elektrik", "Kira"), the manual line's
  /// note, or "Ödeme".
  final String label;

  /// A receipt's "Ortak kısım adı", or a "Kişi…" item's name.
  final String? detail;

  final int amountKurus;

  /// Who is owed this line. For an old payment ("Ödeme"): who paid it, so
  /// it lowers what they owe.
  final String creditorId;
  final String debtorId;

  /// Marked paid with ✓ (a settlement linked to the line).
  final bool paid;

  final String? expenseId;

  /// 'all', 'ortak' or a receipt item id.
  final String? part;
  final String? receiptId;
  final String? entryId;
  final String? createdBy;

  /// Task 44b: a pending or rejected line is listed ("Onay bekliyor",
  /// "Reddedildi") but counts nowhere.
  final ApprovalState approval;
  final String? rejectReason;

  /// The line counts in the balance (approved).
  bool get counts => approval == ApprovalState.approved;

  bool owedToMe(String me) => creditorId == me;

  /// + when the other person owes me, − when I owe them.
  int signedFor(String me) => owedToMe(me) ? amountKurus : -amountKurus;

  /// A "Kişi…" item of a receipt (one line per item).
  bool get isItem =>
      kind == LedgerKind.expense && part != 'all' && part != 'ortak';

  /// "BİM (مجدرة)", "BİM · ortak", "Bisküvi", "Elektrik", "Ödeme".
  String get title {
    final d = detail?.trim();
    switch (kind) {
      case LedgerKind.payment:
        return currentL10n.ledgerPayment;
      case LedgerKind.manual:
        return label.trim().isEmpty ? currentL10n.ledgerManualLine : label;
      case LedgerKind.expense:
        if (part == 'ortak') {
          return d == null || d.isEmpty
              ? currentL10n.ledgerSharedPart(label)
              : currentL10n.ledgerWithDetail(label, d);
        }
        if (isItem && d != null && d.isNotEmpty) return d;
        return label;
    }
  }

  /// The merchant under an item line ("BİM").
  String? get subtitle => isItem ? label : null;

  /// Only the person who is owed ticks ✓; never on an old payment, nor on
  /// a line that isn't approved yet.
  bool canTogglePaid(String me) =>
      kind != LedgerKind.payment && owedToMe(me) && counts;

  /// My own manual line, while unpaid: editable and deletable.
  bool canEdit(String me) =>
      kind == LedgerKind.manual && createdBy == me && !paid;

  LedgerLine copyWith({bool? paid}) => LedgerLine(
    key: key,
    kind: kind,
    date: date,
    label: label,
    detail: detail,
    amountKurus: amountKurus,
    creditorId: creditorId,
    debtorId: debtorId,
    paid: paid ?? this.paid,
    expenseId: expenseId,
    part: part,
    receiptId: receiptId,
    entryId: entryId,
    createdBy: createdBy,
    approval: approval,
    rejectReason: rejectReason,
  );
}

/// A row of group_ledger.
LedgerLine ledgerLineFromRow(Map<String, dynamic> row) => LedgerLine(
  key: row['line_key'] as String,
  kind: LedgerKind.values.byName(row['kind'] as String),
  date: DateTime.parse(row['line_date'] as String).toLocal(),
  label: row['label'] as String? ?? '',
  detail: row['detail'] as String?,
  amountKurus: row['amount_kurus'] as int,
  creditorId: row['creditor_id'] as String,
  debtorId: row['debtor_id'] as String,
  paid: row['paid'] as bool,
  expenseId: row['expense_id'] as String?,
  part: row['part'] as String?,
  receiptId: row['receipt_id'] as String?,
  entryId: row['entry_id'] as String?,
  createdBy: row['created_by'] as String?,
  approval: ApprovalState.fromName(row['approval'] as String?),
  rejectReason: row['reject_reason'] as String?,
);

/// The balance between me and the other person: the unpaid approved lines
/// (an old payment always counts). + they owe me, − I owe them.
int pairBalance(Iterable<LedgerLine> lines, String me) => lines
    .where((l) => !l.paid && l.counts)
    .fold(0, (sum, l) => sum + l.signedFor(me));

/// One month of the ledger.
class LedgerMonth {
  const LedgerMonth(this.month, this.lines);

  /// The 1st of the month.
  final DateTime month;

  /// Newest first.
  final List<LedgerLine> lines;
}

/// The lines by month, newest month first, newest line first.
List<LedgerMonth> ledgerMonths(Iterable<LedgerLine> lines) {
  final byMonth = <DateTime, List<LedgerLine>>{};
  for (final l in lines) {
    byMonth.putIfAbsent(DateTime(l.date.year, l.date.month), () => []).add(l);
  }
  final months = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final m in months)
      LedgerMonth(m, byMonth[m]!..sort((a, b) => b.date.compareTo(a.date))),
  ];
}
