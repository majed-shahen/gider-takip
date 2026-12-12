import '../../../core/models/expense_category.dart';
import '../../../core/utils/text_utils.dart';
import 'merchant_categories.dart';
import 'sms_parser.dart';

/// "MIGROS KADIKOY" → "Migros Kadikoy". Banks mostly write merchants in
/// ASCII capitals, where "I" stands for "i" (Turkish lowercasing would make
/// it "Mıgros"). Only when the name has Turkish letters ("ŞOK", "İŞ") are
/// the Turkish rules used.
String merchantTitle(String merchant) {
  if (RegExp('[ÇĞİÖŞÜçğıöşü]').hasMatch(merchant)) return trTitleCase(merchant);
  return merchant
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0] + w.substring(1).toLowerCase())
      .join(' ');
}

/// A bank purchase waiting on BankAlert (public.bank_transactions, status
/// pending). Only these fields exist: no message, code, card or account.
class BankTransaction {
  const BankTransaction({
    required this.id,
    required this.bank,
    required this.merchant,
    required this.amountKurus,
    required this.occurredAt,
    required this.kind,
  });

  final String id;
  final String bank;

  /// As the bank wrote it: "KENT KART ISLETME".
  final String merchant;
  final int amountKurus;
  final DateTime occurredAt;
  final BankTxKind kind;

  /// "Kent Kart Isletme": the title on BankAlert and of the saved expense.
  String get title => merchantTitle(merchant);

  ExpenseCategory get suggestedCategory => suggestCategory(merchant);

  bool get isOnlineCode => kind == BankTxKind.onlineOtp;
}
