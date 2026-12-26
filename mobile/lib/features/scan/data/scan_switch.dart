import '../../../core/models/bill_type.dart';
import '../../../core/models/expense_category.dart';
import 'scanned_bill.dart';
import 'scanned_receipt.dart';
import '../../../core/l10n/l10n.dart';

/// "Fatura mı?" / "Fiş mi?": the AI took a bill for a receipt (or the other
/// way round). The values already read move to the other review screen; no
/// new scan, so the daily limit isn't used again.

/// A receipt read as a bill: the shop becomes the company and what was paid
/// the amount. Type Diğer and no due date: the user picks them.
ScannedBill billFromReceipt(ScannedReceipt receipt) {
  final itemsTotal = receipt.items.fold(0, (sum, i) => sum + i.totalKurus);
  final paid = itemsTotal - receipt.discountKurus;
  final amount = paid > 0 ? paid : receipt.totalKurus;
  final merchant = receipt.merchant.trim();
  return ScannedBill(
    type: BillType.diger,
    company: merchant.isEmpty || merchant == unknownMerchant ? null : merchant,
    amountKurus: amount > 0 ? amount : null,
  );
}

/// A bill read as a receipt: one item "Elektrik faturası" in the Fatura
/// category with the bill's amount (₺0, highlighted, when it wasn't read).
ScannedReceipt receiptFromBill(ScannedBill bill) {
  final title = currentL10n.paidBillTitle(bill.type.label);
  final amount = bill.amountKurus ?? 0;
  return ScannedReceipt(
    status: ScanStatus.ok,
    merchant: bill.company ?? title,
    totalKurus: amount,
    items: [
      ScannedItem(
        name: title,
        totalKurus: amount,
        category: ExpenseCategory.fatura,
        warning: amount == 0 ? ScanWarning.priceMissing : null,
      ),
    ],
    warnings: {
      ScanWarning.dateMissing,
      if (amount == 0) ScanWarning.totalMissing,
    },
  );
}

/// The merchant the function uses when a receipt shows no shop name.
const unknownMerchant = 'Fiş';
