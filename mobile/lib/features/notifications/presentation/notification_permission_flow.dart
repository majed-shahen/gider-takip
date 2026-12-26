import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/local_notifications.dart';
import '../providers/notification_providers.dart';
import '../../../core/l10n/l10n.dart';

/// Shown before Android's notification permission dialog.
String get notificationPermissionExplanation =>
    currentL10n.notifPermissionExplanation;

String get remindersDeniedMessage => currentL10n.notifRemindersDenied;

String get bankNotificationsDeniedMessage => currentL10n.notifBankDenied;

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
        title: context.l10n.notifPermissionOffTitle,
        message: context.l10n.notifPermissionOffMessage,
        action: context.l10n.notifOpenSettings,
      );
      if (open) await ref.read(localNotificationsProvider).openSettings();
      return false;
    case NotificationPermission.denied:
      final agreed = await showConfirmDialog(
        context,
        title: context.l10n.notifAllowTitle,
        message: notificationPermissionExplanation,
        action: context.l10n.notifAllow,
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
String get backgroundWorkTitle => currentL10n.notifBackgroundTitle;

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
    action: context.l10n.notifTurnOn,
    cancel: context.l10n.notifNotNow,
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
