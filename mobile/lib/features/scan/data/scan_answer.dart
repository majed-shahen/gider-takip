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
  const ReceiptAnswer(this.receipt, {this.json});

  final ScannedReceipt receipt;

  /// The function's JSON as it came, kept so an open review can come back
  /// after Android killed the app (task 49). Null in tests' fakes.
  final Map<String, dynamic>? json;
}

class BillAnswer extends ScanAnswer {
  const BillAnswer(this.bill, {this.json});

  final ScannedBill bill;

  /// See [ReceiptAnswer.json].
  final Map<String, dynamic>? json;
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
        json: json,
      );
    }
    return ReceiptAnswer(ScannedReceipt.fromJson(json), json: json);
  } on Object {
    throw const ScanException(ScanError.failed);
  }
}
