import 'scan_error.dart';
import 'scanned_bill.dart';
import 'scanned_receipt.dart';

/// What scan-receipt answered for one photo: a receipt (also an unreadable
/// photo or "not a receipt or bill", see [ScannedReceipt.status]) or a
/// utility bill.
sealed class ScanAnswer {
  const ScanAnswer();
}

class ReceiptAnswer extends ScanAnswer {
  const ReceiptAnswer(this.receipt);

  final ScannedReceipt receipt;
}

class BillAnswer extends ScanAnswer {
  const BillAnswer(this.bill);

  final ScannedBill bill;
}

/// The function's JSON → [ScanAnswer]. `document_type` "bill" is a bill;
/// anything else (receipt, unknown, or an older function without the field)
/// is read as before. Throws [ScanException] (failed) when it doesn't fit.
ScanAnswer parseScanDocument(Object? data) {
  try {
    final json = (data as Map).cast<String, dynamic>();
    if (json['document_type'] == 'bill' && json['status'] == 'ok') {
      return BillAnswer(
        ScannedBill.fromJson((json['bill'] as Map).cast<String, dynamic>()),
      );
    }
    return ReceiptAnswer(ScannedReceipt.fromJson(json));
  } on Object {
    throw const ScanException(ScanError.failed);
  }
}
