import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/today_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bank/providers/bank_providers.dart';
import '../../bills/providers/bills_providers.dart';
import '../../budget/providers/budget_providers.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/providers/groups_providers.dart';
import '../../profile/providers/language_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/notification_center.dart';
import '../data/notification_center_repository.dart';

final notificationCenterRepositoryProvider =
    Provider<NotificationCenterRepository>(
      (ref) => SupabaseNotificationCenterRepository(Supabase.instance.client),
    );

/// my_notifications(). Loads again with the groups and the approvals, so
/// answering an approval (or the refresh on resume, approvalNotifyProvider)
/// updates the bell together with the Ortak Ev badge.
final serverNotificationsProvider = FutureProvider<List<ServerNotification>>((
  ref,
) async {
  final session = ref.watch(userSessionProvider);
  if (session == null) return const [];
  ref.watch(myGroupsProvider);
  ref.watch(approvalsProvider);
  return ref.read(notificationCenterRepositoryProvider).fetch();
});

/// Every row of Bildirimler, newest first (buildNotifications). Whatever
/// isn't loaded yet (or failed) simply adds nothing.
final notificationsProvider = Provider<List<AppNotification>>((ref) {
  ref.watch(todayProvider);
  // The rows are text: built again in a new language.
  ref.watch(appLanguageProvider);
  return buildNotifications(
    server: ref.watch(serverNotificationsProvider).value ?? const [],
    groups: ref.watch(myGroupsProvider).value ?? const [],
    bills: ref.watch(billsProvider).value ?? const [],
    recurring: ref.watch(recurringExpensesProvider).value ?? const [],
    bankPending: ref.watch(bankTransactionsProvider).value ?? const [],
    budgets: ref.watch(budgetProgressProvider),
    expenses: ref.watch(loadedExpensesProvider),
    myId: ref.watch(authProvider)?.id,
    now: ref.read(clockProvider)(),
    settings: ref.watch(reminderSettingsProvider),
  );
});

/// When Bildirimler was last opened (any device). Null: never.
final notificationsSeenAtProvider = Provider<DateTime?>(
  (ref) => ref.watch(profileProvider).value?.notificationsSeenAt,
);

/// The red number on the bell.
final unreadNotificationCountProvider = Provider<int>((ref) {
  final seenAt = ref.watch(notificationsSeenAtProvider);
  return ref
      .watch(notificationsProvider)
      .where((n) => n.isUnread(seenAt))
      .length;
});

/// Opening Bildirimler marks everything read, on the server (so other
/// devices see it too). Offline: the badge stays until the next time.
Future<void> markNotificationsSeen(WidgetRef ref) async {
  try {
    final at = await ref.read(notificationCenterRepositoryProvider).markSeen();
    ref.read(profileProvider.notifier).setNotificationsSeenAt(at);
  } on Object {
    return;
  }
}

/// Pull to refresh on Bildirimler.
Future<void> refreshNotifications(WidgetRef ref) async {
  ref.invalidate(approvalsProvider);
  ref.invalidate(bankTransactionsProvider);
  ref.invalidate(billsProvider);
  try {
    ref.invalidate(serverNotificationsProvider);
    await ref.read(serverNotificationsProvider.future);
  } on Object {
    // Shown as it was; the next refresh tries again.
  }
}
