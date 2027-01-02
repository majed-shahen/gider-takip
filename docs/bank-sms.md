# Bank SMS reading (task 34, Android only)

Payım reads bank SMS **on the phone** and suggests the purchases it finds on the
"Banka harcamaları" screen (BankAlert). Nothing is saved until the user taps **Kaydet**; **Yoksay**
hides a suggestion for good.

## Privacy rules
- Parsing happens only on the phone, with rules: `mobile/lib/features/bank/data/sms_parser.dart`.
  No SMS text goes to Gemini, the server or a log.
- The parser copies out only **bank name, merchant, amount, date/time and kind**
  (`BankPurchase`). The message itself is dropped right after parsing.
- **Never stored or logged:** the raw SMS, balance or limit, card digits, account / IBAN
  numbers, one-time passwords (şifre / OTP), reference codes, sender names in transfers.
  - Card masks ("**** 4417") and any run of 4+ digits are removed from the merchant.
  - The database refuses a merchant with 6+ digits in a row (`bank_transactions_merchant_clean`,
    migration 0017).
  - The `card_last4` column was dropped in 0017.
- **Duplicate SMS:** `fingerprint` = bank | kind | merchant | amount | minute when the SMS text
  has a date and time (Ziraat). When it has none, the time comes from the phone, and the inbox,
  the live SMS and a paste can differ by seconds or minutes (a pasted SMS has no sender, so its
  bank is "Banka"). So then it is kind | merchant | amount | **day** (task 37). It holds nothing
  secret. `unique (user_id, fingerprint)` makes the same SMS count once, even after Yoksay.
  Trade-off: two identical purchases on the same day from such a bank become one suggestion; the
  second has to be added in Gider Ekle.
- **Pasted SMS** ("SMS yapıştır") follow the same rules, and the text field is cleared right after
  reading.

## How messages arrive
- **Permission:** `READ_SMS` + `RECEIVE_SMS`, asked from the Profil switch "Banka mesajlarını oku"
  (`profiles.bank_reading_enabled`).
  - An explanation is shown first.
  - **Declined:** the switch stays off, and "SMS yapıştır" still works.
  - **"Don't ask again":** the app offers Android settings instead.
- **Inbox:** the last 30 days are read when the app starts and whenever it comes back to the
  foreground. Pull down on BankAlert to read again.
- **While the app is open:** new SMS arrive through a receiver that is registered only while the
  app runs. It accepts only broadcasts sent with `BROADCAST_SMS`, like the manifest receiver
  (SEC-16).
- **No plugin:** the Kotlin side is `MainActivity.kt` (MethodChannel `payim/sms`, EventChannel
  `payim/sms/incoming`).
- **Google Play** restricts the SMS permissions to default SMS apps and a few exceptions. That's
  fine for this project (a sideloaded APK); a Play release would need the notification-listener
  route instead.
- **SMS-free build:** `flutter build apk --dart-define=SMS=false` merges
  `src/nosms/AndroidManifest.xml`, which removes `READ_SMS`, `RECEIVE_SMS` and `BankSmsReceiver`,
  and hides the bank switch (`smsReadingBuild` in `sms_source.dart`). "SMS yapıştır" still works.
- **While the app is closed or in the background (task 35):** `BankSmsReceiver.kt` is
  registered in the manifest (only the system can send it, `BROADCAST_SMS`). It returns at once
  when the app is on screen (the live stream above handles that) or when the flag
  `notify_when_closed` is off. The app writes that flag (`setBackgroundEnabled` on `payim/sms`):
  on only while signed in, the bank switch is on and the SMS permission is granted.
  - **One parser:** Kotlin never parses. It starts a headless Flutter engine and calls
    `bankSmsBackground` in `main.dart` with the message as an in-memory argument; that runs the
    same `parseBankSms` as the app (`features/bank/background/bank_sms_background.dart`). So
    there is no second set of rules that could drift, and `sms_parser_test.dart` covers both
    paths; `bank_background_test.dart` tests the notification step.
  - **Only a purchase** shows a notification: title "Yeni banka harcaması" ("New bank expense" in
    English, the language saved on the phone), text merchant + amount ("Kent Kart Isletme ₺105").
    The notification is `private` (SEC-12): on the lock screen Android shows its content only if
    the user allows sensitive content there. It is built only from the parsed
    merchant and amount, so it can never contain the şifre, reference, balance, card or account
    numbers. Havale, codes without merchant and amount, balance and campaigns show nothing.
  - **The same SMS twice** replaces its notification (the id is a hash of the fingerprint).
  - **Nothing goes to the server** from the background. Tapping the notification opens Banka
    harcamaları, which reads the inbox and adds the candidate as usual.
  - **Known limits:** Xiaomi / MIUI and some other brands may block the receiver unless the app
    may autostart (Profil shows a hint on Xiaomi). If notifications are not allowed, messages are
    still picked up the next time the app opens.

## Rules
Matching runs on a folded copy: lower case, Turkish letters → ASCII. So "HARCAMANIZ" and
"harcamanız" are the same.

| Rule | Example | Result | Status |
|---|---|---|---|
| Ziraat online-payment code | `KENT KART ISLETME isyerinden 08.12.2026 15:58 tarihli 105,00TL harcamaniz icin sifre:XXXXXX Referans:XXXXXXXX… B001` | Purchase, **Online ödeme (onay kodu)**, date from the text | **Verified** (real message) |
| Ziraat incoming havale | `Sayin …, … tarafindan, XXXXXXXX nolu hesabiniza 570,00 TL havale aktarilmistir. B001` | Ignored (incoming money) | **Verified** (real message) |
| Card purchase | `**** 4417 kartınızla ŞOK MARKET'ten 380,05 TL harcama yapılmıştır.` | Purchase | Unverified |
| Amount first | `1.250,90 TL tutarındaki harcamanız MIGROS üye işyerinde …` | Purchase | Unverified |
| Merchant first | `MIGROS üye işyerinde … 250,00 TL harcama …`, `YEMEKSEPETI isyerinden 99,90 TL odeme icin dogrulama kodunuz …` | Purchase; online code when it has şifre / kod / doğrulama | Unverified |
| Havale / EFT / FAST | `… 500,00 TL EFT gonderilmistir` | Ignored | Unverified wording |
| Money in | `Hesabiniza … yatirilmistir / aktarilmistir` | Ignored (no income feature yet) | Unverified wording |
| Balance / limit, campaign, login code | `Guncel bakiyeniz …`, `Kampanya! …`, `… giris sifreniz: …` | Ignored | Unverified wording |

- **Ziraat** sends no SMS for in-store card purchases or for outgoing transfers. For Ziraat, only
  online payments (the code SMS) appear.
- **An online-code SMS means the payment may still fail.** BankAlert shows it as "Online ödeme
  (onay kodu)" with "Ödeme tamamlanmamış olabilir; kesinleştiyse kaydet."
- **Bank name:** from the sender or the text. Garanti BBVA, İş Bankası, Akbank, Yapı Kredi,
  VakıfBank, Halkbank, QNB and Enpara are recognised by name (**unverified**); Ziraat also by its
  "B001" signature. Otherwise "Banka".
- **Amounts** use `parseTurkishAmount` (`core/utils/turkish_amount.dart`), the same rules as the
  receipt scanner (`scan-receipt/amounts.ts`).
- **Suggested category:** by merchant keywords (`merchant_categories.dart`), e.g. Kent Kart →
  Ulaşım, Migros → Market, Starbucks → Yeme-İçme, otherwise Diğer. The user can change it.
- **Duplicate expense:** an expense of the user's (manual, receipt or bank) with the same amount
  on the same day opens "Bu harcama zaten kayıtlı olabilir" (BankAlert.dc.html):
  - **"Aynı harcama, birleştir":** `merged`, no new expense;
  - **"Farklı harcama, ayrı ekle":** opens Kaydet.

To verify another bank: paste one of its real messages (with the secret parts replaced) into a
test in `mobile/test/sms_parser_test.dart`, adjust the rule if needed, and mark it verified here.
