import 'dart:ui' show DartPluginRegistrant, PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/language_store.dart';
import '../../../core/utils/money_format.dart';
import '../../notifications/data/local_notifications.dart';
import '../../notifications/data/notification_ids.dart';
import '../data/bank_transaction.dart';
import '../data/sms_parser.dart';

/// Bank SMS while the app is closed (task 35).
///
/// BankSmsReceiver.kt gets the SMS from Android, starts a small headless
/// Flutter engine and runs `bankSmsBackground` in main.dart, which calls
/// [runBankSmsBackground] with [body, sender, millis]. The message exists
/// only in this isolate's memory. It is parsed by the SAME parseBankSms
/// as in the app (Kotlin never parses), so the rules can't drift apart.
/// Nothing is sent to the server: tapping the notification opens Banka
/// harcamaları, which reads the inbox and adds the candidate.
Future<void> runBankSmsBackground(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    // No providers here: the language saved on the phone (task 51c), else
    // the phone's, as the app would choose before the profile loads.
    appLanguage = resolveLanguage(
      saved: await const PrefsLanguageStore().read(),
      phone: languageForPhone(PlatformDispatcher.instance.locale),
    );
    await handleBackgroundSms(args, PhoneNotifications());
  } catch (_) {
    // Never log: the error could hold the message.
  } finally {
    // Lets the receiver stop the engine.
    await const MethodChannel('payim/sms/background')
        .invokeMethod<void>('done')
        .catchError((_) {});
  }
}

/// Shows "Yeni banka harcaması" for a purchase; anything else (havale,
/// a code without merchant and amount, balance, campaign…) shows nothing.
/// Returns whether a notification was shown.
Future<bool> handleBackgroundSms(
  List<String> args,
  LocalNotifications notifications,
) async {
  if (args.isEmpty) return false;
  final millis = args.length > 2 ? int.tryParse(args[2]) : null;
  final parsed = parseBankSms(
    args[0],
    sender: args.length > 1 && args[1].isNotEmpty ? args[1] : null,
    receivedAt: millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis),
  );
  if (parsed is! BankPurchase) return false;
  final text = bankNotificationText(parsed);
  await notifications.showBank(
    // The same SMS twice replaces its notification.
    id: notificationId('bank:${parsed.fingerprint}'),
    title: text.title,
    body: text.body,
  );
  return true;
}

/// "Yeni banka harcaması" / "Kent Kart Isletme ₺105". Built only from the
/// merchant and the amount, which never hold the code (şifre), balance,
/// card or account numbers (see parseBankSms).
({String title, String body}) bankNotificationText(BankPurchase purchase) => (
  title: currentL10n.bankNotifyTitle,
  body: currentL10n.bankNotifyBody(
    merchantTitle(purchase.merchant),
    formatKurusCompact(purchase.amountKurus),
  ),
);
