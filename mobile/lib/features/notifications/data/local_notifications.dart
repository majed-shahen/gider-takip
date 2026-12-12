import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/router/app_routes.dart';
import 'reminder_planner.dart';

/// The notification permission on this phone (Android 13+ asks for it).
enum NotificationPermission { granted, denied, permanentlyDenied, unsupported }

/// What a notification opens when tapped (its payload).
const remindersPayload = 'bills';
const bankPayload = 'bank';

/// The screen a tapped notification opens: Faturalar for a reminder,
/// Banka harcamaları for a bank SMS. Null for anything else.
String? routeForPayload(String? payload) => switch (payload) {
  remindersPayload => AppRoutes.bills,
  bankPayload => AppRoutes.bankAlert,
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

  Future<NotificationPermission> status();

  /// Shows Android's permission dialog (when it still can).
  Future<NotificationPermission> request();

  /// The app's notification settings (after "don't ask again").
  Future<void> openSettings();

  /// Xiaomi / Redmi / POCO, whose MIUI stops background work unless
  /// autostart is allowed (Profil shows a hint).
  Future<bool> isXiaomi();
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
/// alarms back after a reboot); the permission and the Xiaomi check go
/// through "payim/notify" in MainActivity.kt.
class PhoneNotifications implements LocalNotifications {
  static const _methods = MethodChannel('payim/notify');

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialized;

  /// One change at a time: a sync that starts while another runs waits,
  /// so their cancels and schedules never interleave.
  Future<void> _queue = Future.value();

  bool get _supported => Platform.isAndroid;

  static const _reminders = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'Fatura hatırlatmaları',
      channelDescription: 'Son ödeme günü ve kira hatırlatmaları',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
    ),
  );

  static const _bank = NotificationDetails(
    android: AndroidNotificationDetails(
      'bank_sms',
      'Banka harcamaları',
      channelDescription: 'Uygulama kapalıyken gelen banka harcamaları',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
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
  Future<void> syncReminders(List<PlannedReminder> plan) =>
      _serial(() async {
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
  Future<bool> isXiaomi() async =>
      _supported && (await _methods.invokeMethod<bool>('isXiaomi') ?? false);
}
