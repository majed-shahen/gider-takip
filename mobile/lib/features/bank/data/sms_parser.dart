import '../../../core/utils/text_utils.dart';
import '../../../core/utils/turkish_amount.dart';

// Reads a bank SMS on the phone, with rules (no AI, no server). Only the
// fields of [BankPurchase] leave this file; the message itself, one-time
// passwords (şifre), reference codes, balances, card and account numbers
// are never copied out. See docs/bank-sms.md for the rules and which banks
// are verified.

/// A purchase, or an online-payment code SMS (the payment may still fail).
enum BankTxKind {
  purchase('purchase'),
  onlineOtp('online_otp');

  const BankTxKind(this.dbValue);

  /// bank_transactions.kind
  final String dbValue;

  static BankTxKind fromDb(String? value) =>
      value == onlineOtp.dbValue ? onlineOtp : purchase;
}

/// Why a message gave no purchase.
enum IgnoreReason {
  /// Havale / EFT / FAST, sent or received.
  transfer,

  /// Money coming in ("hesabınıza … aktarılmıştır").
  incoming,

  /// Balance or limit information.
  balance,

  /// Advertising.
  campaign,

  /// A login / verification code without a merchant and an amount.
  codeOnly,

  /// Not a bank message, or a format the rules don't know.
  notBank,
}

sealed class SmsParse {
  const SmsParse();
}

/// What the app keeps from a purchase SMS: nothing else.
final class BankPurchase extends SmsParse {
  const BankPurchase({
    required this.bank,
    required this.merchant,
    required this.amountKurus,
    required this.occurredAt,
    required this.kind,
    required this.verified,
    this.timeFromText = true,
  });

  /// "Ziraat Bankası", "Garanti BBVA", or "Banka" when unknown.
  final String bank;

  /// Upper case, as the bank writes it, cleaned: "KENT KART ISLETME".
  final String merchant;
  final int amountKurus;
  final DateTime occurredAt;
  final BankTxKind kind;

  /// True when the rule was checked against a real message of that bank.
  final bool verified;

  /// True when the date (and time) was read from the message itself. False
  /// when the SMS has no date and [occurredAt] is when the phone got it.
  final bool timeFromText;

  /// The key that makes the same SMS count once (bank_transactions
  /// .fingerprint): only these non-secret fields.
  ///
  /// With the minute when the time is in the text (the same in every
  /// source). Otherwise only the day and no bank: the inbox time, the live
  /// broadcast's time and a paste a minute later can differ, and a pasted
  /// SMS has no sender (bank "Banka"), yet all must give the same key. So
  /// two identical purchases on the same day from such a bank count once.
  String get fingerprint => timeFromText
      ? '${trFold(bank)}|${kind.dbValue}|$merchant|$amountKurus|'
            '${occurredAt.toIso8601String().substring(0, 16)}'
      : '${kind.dbValue}|$merchant|$amountKurus|'
            '${occurredAt.toIso8601String().substring(0, 10)}';

  @override
  String toString() =>
      'BankPurchase($bank, $merchant, $amountKurus, $occurredAt, '
      '${kind.dbValue})';
}

final class IgnoredSms extends SmsParse {
  const IgnoredSms(this.reason);

  final IgnoreReason reason;

  @override
  String toString() => 'IgnoredSms(${reason.name})';
}

// --- Rules (on the folded text: lower case, no Turkish letters) ------------

const _amount =
    r'(\d{1,3}(?:\.\d{3})*(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?) ?(?:tl|try)\b';

/// Ziraat, VERIFIED with a real message (online-payment code):
/// "KENT KART ISLETME isyerinden 08.12.2026 15:58 tarihli 105,00TL
/// harcamaniz icin sifre:XXXXXX Referans:XXXXXXXX. … B001"
final _ziraatOtp = RegExp(
  r'(?:^|[.!:] )([^.!:]+?) isyerinden (\d{2})\.(\d{2})\.(\d{4}) (\d{2}):(\d{2}) '
  'tarihli $_amount'
  r' harcamaniz icin sifre',
);

/// UNVERIFIED (common form, several banks): "**** 4417 kartınızla ŞOK
/// MARKET'ten 380,05 TL harcama yapılmıştır."
final _cardPurchase = RegExp(
  r'kartinizla (?:\d{2}\.\d{2}\.\d{4}(?: \d{2}:\d{2})? (?:tarihinde )?)?'
  r"([^.!:]+?)(?:'(?:dan|den|tan|ten|da|de|ta|te|a|e|ya|ye))? "
  '$_amount'
  r' (?:tutarinda )?(?:harcama|alisveris|odeme)',
);

/// UNVERIFIED: "250,00 TL tutarındaki harcamanız MIGROS isyerinde …"
final _amountFirst = RegExp(
  '$_amount'
  r' tutarinda(?:ki)? (?:harcama|alisveris|odeme)\w* ([^.!:]+?) (?:uye )?isyerin',
);

/// UNVERIFIED: "… MIGROS üye işyerinde 250,00 TL harcama …", also the
/// online-code form "… isyerinden … 99,90 TL odeme icin dogrulama kodu …".
final _merchantFirst = RegExp(
  r'(?:^|[.!:,] )([^.!:,]+?) (?:uye )?isyerin(?:de|den) (?:[^.!]*? )?'
  '$_amount',
);

final _purchaseWords = RegExp(r'\b(harcama|alisveris|odeme|islem)');
final _codeWords = RegExp(r'\b(sifre|sifreniz|kod|kodu|kodunuz|dogrulama)\b');
final _transferWords = RegExp(r'\b(havale|eft|fast)\b');
final _incomingWords = RegExp(
  r'hesabiniza|aktarilmistir|yatirilmistir|gelen (para|transfer)',
);
final _balanceWords = RegExp(
  r'\b(bakiye|bakiyeniz|kullanilabilir limit|limitiniz)',
);
final _campaignWords = RegExp(
  r'\b(kampanya|firsat|puan kazan|indirim|ozel teklif|hediye)',
);
final _dateTime = RegExp(
  r'(\d{2})\.(\d{2})\.(\d{4})(?:[ ,-]+(?:saat )?(\d{2}):(\d{2}))?',
);

/// Sender / text keyword → bank name. Only Ziraat is verified.
const _banks = [
  ('ziraat', 'Ziraat Bankası'),
  ('garanti', 'Garanti BBVA'),
  ('isbank', 'İş Bankası'),
  ('is bankasi', 'İş Bankası'),
  ('akbank', 'Akbank'),
  ('yapikredi', 'Yapı Kredi'),
  ('yapi kredi', 'Yapı Kredi'),
  ('vakifbank', 'VakıfBank'),
  ('vakif', 'VakıfBank'),
  ('halkbank', 'Halkbank'),
  ('qnb', 'QNB'),
  ('finansbank', 'QNB'),
  ('enpara', 'Enpara'),
];

/// Ziraat signs its messages with a short code like "B001".
final _ziraatSignature = RegExp(r'\bb\d{3}\s*$');

const unknownBank = 'Banka';

/// Reads one SMS. [sender] is the SMS sender (e.g. "ZIRAATBANK"), null for
/// a pasted text; [receivedAt] is used when the text has no date.
SmsParse parseBankSms(String body, {String? sender, DateTime? receivedAt}) {
  final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  final folded = trFold(text);
  // Positions line up only if folding kept the length (it always should).
  final source = folded.length == text.length ? text : trUpper(folded);
  final bank = _bankOf(sender, folded);
  final when = receivedAt ?? DateTime.now();

  BankPurchase? found;

  // 1. Ziraat online-payment code (verified).
  final z = _ziraatOtp.firstMatch(folded);
  if (z != null) {
    found = _purchase(
      merchant: _original(source, folded, z, 1),
      amountText: z.group(7)!,
      occurredAt: _date(
        z.group(4),
        z.group(3),
        z.group(2),
        z.group(5),
        z.group(6),
      ),
      bank: 'Ziraat Bankası',
      kind: BankTxKind.onlineOtp,
      verified: true,
    );
  }

  // 2. General purchase forms (unverified).
  if (found == null) {
    for (final (rule, merchantGroup, amountGroup) in [
      (_cardPurchase, 1, 2),
      (_amountFirst, 2, 1),
      (_merchantFirst, 1, 2),
    ]) {
      final m = rule.firstMatch(folded);
      if (m == null) continue;
      if (rule == _merchantFirst && !_purchaseWords.hasMatch(folded)) continue;
      found = _purchase(
        merchant: _original(source, folded, m, merchantGroup),
        amountText: m.group(amountGroup)!,
        occurredAt: _dateIn(folded) ?? when,
        timeFromText: _dateIn(folded) != null,
        bank: bank,
        kind: _codeWords.hasMatch(folded)
            ? BankTxKind.onlineOtp
            : BankTxKind.purchase,
        verified: false,
      );
      if (found != null) break;
    }
  }
  if (found != null) return found;

  // 3. Why not: the first rule that fits.
  for (final (words, reason) in [
    (_incomingWords, IgnoreReason.incoming),
    (_transferWords, IgnoreReason.transfer),
    (_balanceWords, IgnoreReason.balance),
    (_campaignWords, IgnoreReason.campaign),
    (_codeWords, IgnoreReason.codeOnly),
  ]) {
    if (words.hasMatch(folded)) return IgnoredSms(reason);
  }
  return const IgnoredSms(IgnoreReason.notBank);
}

/// The text of [group] in the original message (same positions as in the
/// folded text, which the rules match on).
String _original(String source, String folded, RegExpMatch m, int group) {
  final text = m.group(group)!;
  final at = folded.indexOf(text, m.start);
  return source.substring(at, at + text.length);
}

BankPurchase? _purchase({
  required String merchant,
  required String amountText,
  required DateTime occurredAt,
  required String bank,
  required BankTxKind kind,
  required bool verified,
  bool timeFromText = true,
}) {
  final amount = parseTurkishAmount(amountText);
  final name = cleanMerchant(merchant);
  if (amount == null || amount <= 0 || name == null) return null;
  return BankPurchase(
    bank: bank,
    merchant: name,
    amountKurus: amount,
    occurredAt: occurredAt,
    kind: kind,
    verified: verified,
    timeFromText: timeFromText,
  );
}

final _greetingWithSep = RegExp(
  r'^(?:say[ıiİI]n|de[ğgĞG]erli)\b[^,:\-–]{0,60}[,:\-–]\s*',
  caseSensitive: false,
);
final _greetingPhrase = RegExp(
  r'^(?:say[ıiİI]n\s+(?:de[ğgĞG]erli\s+)?m[üuÜU][şsŞS]terimiz'
  r'|de[ğgĞG]erli\s+m[üuÜU][şsŞS]terimiz'
  r'|say[ıiİI]n\s+kart\s+sahibi)\b[\s,:\-–]*',
  caseSensitive: false,
);

/// Removes greeting prefixes ("Sayın Müşterimiz", "Sayın Ad Soyad,"), card
/// masks ("**** 4417") and any run of 4+ digits (card, account, reference
/// numbers), trims punctuation, upper case, at most 40 characters. Null when
/// nothing is left.
String? cleanMerchant(String raw) {
  var s = raw
      .trim()
      .replaceFirst(_greetingWithSep, '')
      .replaceFirst(_greetingPhrase, '')
      .replaceAll(RegExp(r'\*+[\s\d]*'), ' ')
      .replaceAll(RegExp(r'\d{4,}'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r"^[\s\-–:,'.]+|[\s\-–:,'.]+$"), '');
  if (s.length > 40) s = s.substring(0, 40).trim();
  if (!RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(s)) return null;
  return trUpper(s);
}

String _bankOf(String? sender, String foldedText) {
  final foldedSender = sender == null ? '' : trFold(sender);
  for (final (key, name) in _banks) {
    if (foldedSender.contains(key)) return name;
  }
  for (final (key, name) in _banks) {
    if (foldedText.contains(key)) return name;
  }
  if (_ziraatSignature.hasMatch(foldedText)) return 'Ziraat Bankası';
  return unknownBank;
}

DateTime? _dateIn(String folded) {
  final m = _dateTime.firstMatch(folded);
  if (m == null) return null;
  return _date(m.group(3), m.group(2), m.group(1), m.group(4), m.group(5));
}

DateTime _date(String? y, String? mo, String? d, String? h, String? mi) =>
    DateTime(
      int.parse(y!),
      int.parse(mo!),
      int.parse(d!),
      int.tryParse(h ?? '') ?? 0,
      int.tryParse(mi ?? '') ?? 0,
    );
