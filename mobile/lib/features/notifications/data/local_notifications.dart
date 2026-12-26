import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/router/app_routes.dart';
import 'notification_ids.dart';
import 'reminder_planner.dart';
import '../../../core/l10n/l10n.dart';

/// The notification permission on this phone (Android 13+ asks for it).
enum NotificationPermission { granted, denied, permanentlyDenied, unsupported }

/// What a notification opens when tapped (its payload).
const remindersPayload = 'bills';
const bankPayload = 'bank';
const approvalsPayload = 'approvals';

/// The one "Onay bekleyen" notification (a new one replaces it).
final approvalsNotificationId = notificationId('approvals');

/// The screen a tapped notification opens: Faturalar for a reminder,
/// Banka harcamaları for a bank SMS, Ortak Ev for approvals (task 44b).
/// Null for anything else.
String? routeForPayload(String? payload) => switch (payload) {
  remindersPayload => AppRoutes.bills,
  bankPayload => AppRoutes.bankAlert,
  approvalsPayload => AppRoutes.groups,
  _ => null,
};

/// Phone notifications (Android only). The app uses [PhoneNotifications];
/// tests use a fake.
abstract class LocalNotifications {
  /// Sets up the channels; [onTap] gets the payload of a notification
  /// tapped while the app runs.
  Future<void> init(void Function(String? payload) onTap);

  /// The payload of the notification that started the app, if any.
  Future<String?> launchPayload();

  /// Makes the scheduled reminders exactly [plan]: the old ones are
  /// cancelled (a paid bill's too), the planned ones (re)scheduled.
  Future<void> syncReminders(List<PlannedReminder> plan);

  /// Cancels every scheduled reminder (switch off, signed out).
  Future<void> cancelReminders();

  /// Shows a "Yeni banka harcaması" notification now. The same [id]
  /// replaces the earlier one.
  Future<void> showBank({
    required int id,
    required String title,
    required String body,
  });

  /// Task 44b: "Onay bekleyen [count] kayıt var"; opens Ortak Ev. Replaces
  /// the earlier one.
  Future<void> showApprovals({required int count});

  Future<NotificationPermission> status();

  /// Shows Android's permission dialog (when it still can).
  Future<NotificationPermission> request();

  /// The app's notification settings (after "don't ask again").
  Future<void> openSettings();

  /// Android's "ignore battery optimizations" dialog for this app (task
  /// 40); completes when it closes. Nothing if already allowed.
  Future<void> requestBatteryExemption();

  /// True once on a phone whose maker is known to stop background work
  /// (Xiaomi, Samsung, Huawei, Oppo, Vivo, OnePlus...) until the user
  /// allows it on a vendor screen.
  Future<bool> shouldAskBackground();

  /// Remembers that the background dialog was shown ("Aç" or not).
  Future<void> markBackgroundAsked();

  /// The maker's autostart / background screen, or the app's details.
  Future<void> openBackgroundSettings();
}

/// Turkey's zone. Turkey has stayed on UTC+3 since 2016, but the zone keeps
/// it right if that ever changes. Loaded once per isolate.
tz.Location turkeyZone() {
  if (_turkey != null) return _turkey!;
  tz_data.initializeTimeZones();
  return _turkey = tz.getLocation('Europe/Istanbul');
}

tz.Location? _turkey;

/// The time in Turkey now, as a plain wall-clock DateTime (what
/// planReminders compares with).
DateTime turkeyNow() {
  final now = tz.TZDateTime.now(turkeyZone());
  return DateTime(now.year, now.month, now.day, now.hour, now.minute);
}

/// flutter_local_notifications for showing and scheduling (it also puts the
/// alarms back after a reboot); the permission and the background
/// settings go through "payim/notify" in MainActivity.kt. Those calls fail
/// silently: a phone that can't open a screen just skips it.
class PhoneNotifications implements LocalNotifications {
  static const _methods = MethodChannel('payim/notify');

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialized;

  /// One change at a time: a sync that starts while another runs waits,
  /// so their cancels and schedules never interleave.
  Future<void> _queue = Future.value();

  bool get _supported => Platform.isAndroid;

  // Getters: the channel names follow the language (Android renames a
  // channel when the app posts to it again with a new name).
  static NotificationDetails get _reminders => NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      currentL10n.channelReminders,
      channelDescription: currentL10n.channelRemindersInfo,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
    ),
  );

  static NotificationDetails get _bank => NotificationDetails(
    android: AndroidNotificationDetails(
      'bank_sms',
      currentL10n.bankTitle,
      channelDescription: currentL10n.channelBankInfo,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
    ),
  );

  static NotificationDetails get _approvals => NotificationDetails(
    android: AndroidNotificationDetails(
      'approvals',
      currentL10n.channelApprovals,
      channelDescription: currentL10n.channelApprovalsInfo,
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
    ),
  );

  Future<void> _ensureInit() => _initialized ??= _initialize(null);

  Future<void> _initialize(void Function(String? payload)? onTap) =>
      _plugin.initialize(
        settings: const InitializationSettings(
          // res/drawable/ic_notification.xml (white receipt).
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: onTap == null
            ? null
            : (response) => onTap(response.payload),
      );

  /// Always initializes again, so [onTap] is set even if a sync already
  /// initialized without it.
  @override
  Future<void> init(void Function(String? payload) onTap) async {
    if (_supported) await (_initialized = _initialize(onTap));
  }

  @override
  Future<String?> launchPayload() async {
    if (!_supported) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }

  @override
  Future<void> syncReminders(List<PlannedReminder> plan) => _serial(() async {
    await _cancelReminders();
    final zone = turkeyZone();
    for (final r in plan) {
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime(
          zone,
          r.at.year,
          r.at.month,
          r.at.day,
          r.at.hour,
          r.at.minute,
        ),
        notificationDetails: _reminders,
        // Inexact: no exact-alarm permission needed; Android may show
        // it a few minutes late, which is fine for a due-date reminder.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
        payload: remindersPayload,
      );
    }
  });

  @override
  Future<void> cancelReminders() => _serial(_cancelReminders);

  Future<void> _cancelReminders() async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.payload == remindersPayload) await _plugin.cancel(id: p.id);
    }
  }

  Future<void> _serial(Future<void> Function() work) {
    if (!_supported) return Future.value();
    final next = _queue.then((_) async {
      await _ensureInit();
      await work();
    });
    // A failed change must not block the next one.
    _queue = next.catchError((_) {});
    return next;
  }

  @override
  Future<void> showBank({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await _ensureInit();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _bank,
      payload: bankPayload,
    );
  }

  @override
  Future<void> showApprovals({required int count}) async {
    if (!_supported) return;
    await _ensureInit();
    await _plugin.show(
      id: approvalsNotificationId,
      title: currentL10n.approvalsNotifyTitle(count),
      body: currentL10n.approvalsNotifyBody,
      notificationDetails: _approvals,
      payload: approvalsPayload,
    );
  }

  @override
  Future<NotificationPermission> status() => _permission('status');

  @override
  Future<NotificationPermission> request() => _permission('request');

  Future<NotificationPermission> _permission(String method) async {
    if (!_supported) return NotificationPermission.unsupported;
    final value = await _methods.invokeMethod<String>(method);
    return NotificationPermission.values.asNameMap()[value] ??
        NotificationPermission.denied;
  }

  @override
  Future<void> openSettings() async {
    if (_supported) await _methods.invokeMethod<void>('openSettings');
  }

  @override
  Future<void> requestBatteryExemption() =>
      _quietly(() => _methods.invokeMethod<void>('requestBatteryExemption'));

  @override
  Future<bool> shouldAskBackground() async {
    var ask = false;
    await _quietly(() async {
      ask = await _methods.invokeMethod<bool>('shouldAskBackground') ?? false;
    });
    return ask;
  }

  @override
  Future<void> markBackgroundAsked() =>
      _quietly(() => _methods.invokeMethod<void>('markBackgroundAsked'));

  @override
  Future<void> openBackgroundSettings() =>
      _quietly(() => _methods.invokeMethod<void>('openBackgroundSettings'));

  /// Android only; any platform error is ignored.
  Future<void> _quietly(Future<void> Function() call) async {
    if (!_supported) return;
    try {
      await call();
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }
}
