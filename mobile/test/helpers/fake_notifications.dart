import 'package:mobile/features/notifications/data/local_notifications.dart';
import 'package:mobile/features/notifications/data/reminder_planner.dart';
import 'package:mobile/features/notifications/data/notification_center.dart';
import 'package:mobile/features/notifications/data/notification_center_repository.dart';

/// Phone notifications in tests: what is scheduled and shown, the
/// permission, and taps. Default: allowed, so switches turn on silently.
class FakeNotifications implements LocalNotifications {
  NotificationPermission permission = NotificationPermission.granted;

  /// What Android's dialog answers.
  NotificationPermission requestAnswer = NotificationPermission.granted;

  /// A maker known to stop background work (Xiaomi, Samsung...).
  bool knownBrand = false;

  /// What the phone remembers about the background dialog.
  bool backgroundAsked = false;

  int batteryRequests = 0;
  int backgroundSettingsOpened = 0;

  /// The payload of the notification that "started the app".
  String? launch;

  /// Scheduled reminders by id (like Android's pending alarms).
  final scheduled = <int, PlannedReminder>{};

  /// Shown bank notifications, oldest first.
  final shown = <({int id, String title, String body})>[];

  int syncs = 0;
  int requests = 0;
  int settingsOpened = 0;
  void Function(String? payload)? _onTap;

  /// The user taps a notification while the app runs.
  void tap(String? payload) => _onTap?.call(payload);

  /// The scheduled texts, soonest first.
  List<String> get scheduledBodies {
    final list = scheduled.values.toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    return [for (final r in list) r.body];
  }

  @override
  Future<void> init(void Function(String? payload) onTap) async =>
      _onTap = onTap;

  @override
  Future<String?> launchPayload() async => launch;

  @override
  Future<void> syncReminders(List<PlannedReminder> plan) async {
    syncs++;
    scheduled
      ..clear()
      ..addEntries([for (final r in plan) MapEntry(r.id, r)]);
  }

  @override
  Future<void> cancelReminders() async => scheduled.clear();

  @override
  Future<void> showBank({
    required int id,
    required String title,
    required String body,
  }) async {
    // Like Android: the same id replaces the shown notification.
    shown
      ..removeWhere((n) => n.id == id)
      ..add((id: id, title: title, body: body));
  }

  /// The counts of the "Onay bekleyen" notifications shown (task 44b).
  final approvalCounts = <int>[];

  @override
  Future<void> showApprovals({required int count}) async =>
      approvalCounts.add(count);

  @override
  Future<NotificationPermission> status() async => permission;

  @override
  Future<NotificationPermission> request() async {
    requests++;
    permission = requestAnswer;
    return permission;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<void> requestBatteryExemption() async => batteryRequests++;

  @override
  Future<bool> shouldAskBackground() async => knownBrand && !backgroundAsked;

  @override
  Future<void> markBackgroundAsked() async => backgroundAsked = true;

  @override
  Future<void> openBackgroundSettings() async => backgroundSettingsOpened++;
}

/// my_notifications / mark_notifications_seen (task 45), in memory.
class FakeNotificationCenter implements NotificationCenterRepository {
  /// What my_notifications returns.
  final rows = <ServerNotification>[];

  /// The server's now when Bildirimler is opened.
  DateTime Function() clock = DateTime.now;

  int markSeenCalls = 0;

  @override
  Future<List<ServerNotification>> fetch() async => [...rows];

  @override
  Future<DateTime> markSeen() async {
    markSeenCalls++;
    return clock();
  }
}
