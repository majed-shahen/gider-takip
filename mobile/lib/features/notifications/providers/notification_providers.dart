import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../bills/providers/bills_providers.dart';
import '../../groups/data/approval.dart';
import '../../groups/providers/groups_providers.dart';
import '../../profile/providers/language_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/local_notifications.dart';
import '../data/reminder_planner.dart';

/// Phone notifications. Tests override this with a fake.
final localNotificationsProvider = Provider<LocalNotifications>(
  (ref) => PhoneNotifications(),
);

/// The time in Turkey, which reminders are planned in. Tests override it.
final turkeyNowProvider = Provider<DateTime Function()>((ref) => turkeyNow);

class NotificationPermissionNotifier
    extends AsyncNotifier<NotificationPermission> {
  @override
  Future<NotificationPermission> build() =>
      ref.read(localNotificationsProvider).status();

  /// Android's permission dialog.
  Future<NotificationPermission> request() async {
    final result = await ref.read(localNotificationsProvider).request();
    if (ref.mounted) state = AsyncData(result);
    return result;
  }
}

final notificationPermissionProvider =
    AsyncNotifierProvider<
      NotificationPermissionNotifier,
      NotificationPermission
    >(NotificationPermissionNotifier.new);

/// The screen a tapped notification asked for, until it's opened. Set by
/// [notificationTapProvider]; opened by the App (or by the splash, which
/// first goes Home so Back returns there).
class PendingNotificationRoute extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String route) => state = route;

  /// The route, cleared so it opens only once.
  String? take() {
    final route = state;
    state = null;
    return route;
  }
}

final pendingNotificationRouteProvider =
    NotifierProvider<PendingNotificationRoute, String?>(
      PendingNotificationRoute.new,
    );

/// Listens for notification taps (and the one that started the app) and
/// turns them into [pendingNotificationRouteProvider]. Kept alive by App.
final notificationTapProvider = Provider<void>((ref) {
  final notifications = ref.read(localNotificationsProvider);
  void open(String? payload) {
    final route = routeForPayload(payload);
    if (route != null && ref.mounted) {
      ref.read(pendingNotificationRouteProvider.notifier).set(route);
    }
  }

  Future<void> start() async {
    await notifications.init(open);
    open(await notifications.launchPayload());
  }

  start().ignore();
});

/// Keeps the scheduled bill and rent reminders equal to planReminders on
/// the current data (task 35). Kept alive by App.
///
/// - Re-plans whenever bills, recurring items, groups, the "Son ödeme
///   günü hatırlat" switch or the reminder settings (task 40) change (paying a bill cancels its reminders,
///   a new amount or day reschedules them).
/// - When the app comes back, fetches bills and recurring items fresh: a
///   bill another member paid meanwhile is cancelled.
/// - Signed out or switched off: nothing scheduled.
final reminderSyncProvider = Provider<void>((ref) {
  final notifications = ref.read(localNotificationsProvider);
  final session = ref.watch(userSessionProvider);
  if (session == null) {
    notifications.cancelReminders().ignore();
    return;
  }
  // Wait for the saved switch: its default (on) isn't the user's choice.
  if (!ref.watch(profileProvider).hasValue) return;
  if (!ref.watch(billRemindersProvider)) {
    notifications.cancelReminders().ignore();
    return;
  }

  final bills = ref.watch(billsProvider);
  final recurring = ref.watch(recurringExpensesProvider);
  final groups = ref.watch(myGroupsProvider);
  final settings = ref.watch(reminderSettingsProvider);
  // A new language plans again: the scheduled texts are in the old one.
  ref.watch(appLanguageProvider);
  // Never plan from half-loaded (or failed) data: it would cancel
  // reminders that are still due.
  if (!bills.hasValue || !recurring.hasValue || !groups.hasValue) return;

  final now = ref.read(turkeyNowProvider);

  /// [fresh]: from the database instead of the loaded lists.
  Future<void> sync({required bool fresh}) async {
    var billList = bills.requireValue;
    var recurringList = recurring.requireValue;
    if (fresh) {
      final repo = ref.read(billsRepositoryProvider);
      billList = await repo.fetchBills(session.$1);
      recurringList = await repo.fetchRecurring(session.$1);
      if (!ref.mounted) return;
    }
    await notifications.syncReminders(
      planReminders(
        bills: billList,
        recurring: recurringList,
        groups: groups.requireValue,
        myId: session.$1,
        enabled: true,
        now: now(),
        settings: settings,
      ),
    );
  }

  sync(fresh: false).ignore();

  // Offline on resume: the fetch fails and the reminders stay as they are.
  final lifecycle = AppLifecycleListener(
    onResume: () => sync(fresh: true).ignore(),
  );
  ref.onDispose(lifecycle.dispose);
});

/// Task 44b: no server push yet. On start and whenever the app comes back,
/// "Onay bekleyen N kayıt var" if something new waits for my answer (the
/// same items don't notify twice while the app runs). Kept alive by App.
final approvalNotifyProvider = Provider<void>((ref) {
  final session = ref.watch(userSessionProvider);
  if (session == null) return;
  var shown = <String>{};

  Future<void> check() async {
    final List<ApprovalItem> items;
    try {
      items = await ref.read(approvalsProvider.future);
    } on Object {
      return; // Offline: try again on the next resume.
    }
    if (!ref.mounted) return;
    final fresh = newPendingKeys(items, shown);
    final waiting = [
      for (final i in items)
        if (i.isMineToAnswer) i.key,
    ];
    shown = waiting.toSet();
    if (fresh.isEmpty) return;
    await ref
        .read(localNotificationsProvider)
        .showApprovals(count: waiting.length);
  }

  check().ignore();
  final lifecycle = AppLifecycleListener(
    onResume: () {
      ref.invalidate(approvalsProvider);
      check().ignore();
    },
  );
  ref.onDispose(lifecycle.dispose);
});
