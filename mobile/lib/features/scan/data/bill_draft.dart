import '../../../core/models/expense.dart';
import '../../bills/data/bill.dart';
import 'scanned_bill.dart';
import '../../../core/l10n/l10n.dart';

/// "Faturayı kontrol et": the bill as the user is correcting it. Pure, so
/// the rules (what blocks Kaydet) are tested without the screen.
class BillDraft {
  const BillDraft({
    required this.type,
    this.company,
    this.amountKurus,
    this.dueDate,
    this.periodMonth,
    this.edited = false,
  });

  factory BillDraft.fromScan(ScannedBill bill) => BillDraft(
    type: bill.type,
    company: bill.company,
    amountKurus: bill.amountKurus,
    dueDate: bill.dueDate,
    periodMonth: bill.periodMonth,
  );

  final BillType type;
  final String? company;
  final int? amountKurus;
  final DateTime? dueDate;
  final DateTime? periodMonth;

  /// Changed by the user (leaving then asks first).
  final bool edited;

  bool get amountMissing => (amountKurus ?? 0) <= 0;
  bool get dueDateMissing => dueDate == null;

  /// Why Kaydet can't save yet, or null.
  String? get blockReason => amountMissing
      ? currentL10n.billNeedAmount
      : dueDateMissing
      ? currentL10n.billNeedDueDate
      : null;

  BillDraft withType(BillType value) => _copy(type: value);

  /// Empty text clears it.
  BillDraft withCompany(String value) {
    final text = value.trim();
    return _copy(company: () => text.isEmpty ? null : text);
  }

  BillDraft withAmount(int kurus) => _copy(amountKurus: () => kurus);

  BillDraft withDueDate(DateTime date) =>
      _copy(dueDate: () => DateTime(date.year, date.month, date.day));

  /// Null clears it ("Dönem bilinmiyor").
  BillDraft withPeriod(DateTime? month) => _copy(
    periodMonth: () => month == null ? null : DateTime(month.year, month.month),
  );

  /// What was read, with the corrections (for switching to a receipt).
  ScannedBill toScanned() => ScannedBill(
    type: type,
    company: company,
    amountKurus: amountMissing ? null : amountKurus,
    dueDate: dueDate,
    periodMonth: periodMonth,
  );

  /// The unpaid bill to save. Only when [blockReason] is null.
  Bill toBill({
    required String id,
    required String imagePath,
    String? groupId,
  }) {
    assert(blockReason == null);
    return Bill(
      id: id,
      type: type,
      amountKurus: amountKurus!,
      dueDate: dueDate!,
      owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
      groupId: groupId,
      company: company,
      periodMonth: periodMonth,
      imagePath: imagePath,
    );
  }

  BillDraft _copy({
    BillType? type,
    String? Function()? company,
    int? Function()? amountKurus,
    DateTime? Function()? dueDate,
    DateTime? Function()? periodMonth,
  }) => BillDraft(
    type: type ?? this.type,
    company: company == null ? this.company : company(),
    amountKurus: amountKurus == null ? this.amountKurus : amountKurus(),
    dueDate: dueDate == null ? this.dueDate : dueDate(),
    periodMonth: periodMonth == null ? this.periodMonth : periodMonth(),
    edited: true,
  );
}
