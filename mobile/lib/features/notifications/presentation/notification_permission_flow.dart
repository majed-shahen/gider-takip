import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/local_notifications.dart';
import '../providers/notification_providers.dart';

/// Shown before Android's notification permission dialog.
const notificationPermissionExplanation =
    'Payım, faturaların son ödeme gününden önce ve kira gibi tekrarlanan '
    'giderlerden bir gün önce telefonuna bildirim gönderir. Banka '
    "SMS'lerini okuma açıksa, uygulama kapalıyken gelen banka harcamalarını "
    'da haber verir.';

const remindersDeniedMessage =
    'Bildirim izni verilmedi. Hatırlatmalar uygulama içinde görünmeye devam '
    'eder.';

const bankNotificationsDeniedMessage =
    'Bildirim izni verilmedi; yeni banka harcamalarını uygulamayı açınca '
    'görürsün.';

/// Makes sure the app may post notifications: explains first, then asks
/// Android. True when allowed (or on a phone without the permission, where
/// only the in-app card works). Declined: shows [deniedMessage].
Future<bool> ensureNotificationPermission(
  BuildContext context,
  WidgetRef ref, {
  required String deniedMessage,
}) async {
  // Fresh: it may have changed in Android settings since the app started.
  ref.invalidate(notificationPermissionProvider);
  var permission = await ref.read(notificationPermissionProvider.future);
  if (!context.mounted) return false;
  switch (permission) {
    case NotificationPermission.granted:
    case NotificationPermission.unsupported:
      return true;
    case NotificationPermission.permanentlyDenied:
      final open = await showConfirmDialog(
        context,
        title: 'Bildirim izni kapalı',
        message:
            'Android bu izni artık sormuyor. Ayarlar › Bildirimler '
            'bölümünden Payım için açabilirsin.',
        action: 'Ayarları aç',
      );
      if (open) await ref.read(localNotificationsProvider).openSettings();
      return false;
    case NotificationPermission.denied:
      final agreed = await showConfirmDialog(
        context,
        title: 'Bildirimlere izin ver',
        message: notificationPermissionExplanation,
        action: 'İzin ver',
      );
      if (!agreed) return false;
      permission = await ref
          .read(notificationPermissionProvider.notifier)
          .request();
      if (!context.mounted) return false;
      if (permission != NotificationPermission.granted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(deniedMessage)));
        return false;
      }
      return true;
  }
}

/// Shown once on phones whose maker stops background work (task 40).
const backgroundWorkTitle =
    'Bildirimlerin zamanında gelmesi için arka planda çalışmaya izin ver';

/// After the notification permission (task 40): Android's "ignore battery
/// optimizations" dialog, then, once and only on a maker known to stop
/// background work, a dialog that opens the maker's autostart screen.
/// Never fails: a phone that can't open a screen just skips it.
Future<void> ensureBackgroundWork(BuildContext context, WidgetRef ref) async {
  final notifications = ref.read(localNotificationsProvider);
  await notifications.requestBatteryExemption();
  if (!context.mounted) return;
  final ask = await notifications.shouldAskBackground();
  if (!ask || !context.mounted) return;
  final open = await showConfirmDialog(
    context,
    title: backgroundWorkTitle,
    action: 'Aç',
    cancel: 'Şimdi değil',
  );
  await notifications.markBackgroundAsked();
  if (open) await notifications.openBackgroundSettings();
}

/// "Son ödeme günü hatırlat" (Profil and Faturalar). Turning it on asks for
/// the notification permission first; declined: it stays off (null =
/// cancelled, see SavedSwitch). Then the background permissions
/// ([ensureBackgroundWork]).
Future<bool?> setBillReminders(
  BuildContext context,
  WidgetRef ref,
  bool on,
) async {
  final profile = ref.read(profileProvider.notifier);
  if (!on) return profile.setBillReminders(false);
  final allowed = await ensureNotificationPermission(
    context,
    ref,
    deniedMessage: remindersDeniedMessage,
  );
  if (!allowed) return null;
  final saved = await profile.setBillReminders(true);
  if (saved && context.mounted) await ensureBackgroundWork(context, ref);
  return saved;
}
