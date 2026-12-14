import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/debug_log.dart';
import 'notification_center.dart';

/// The server side of Bildirimler (migration 0025). Tests use a fake.
abstract class NotificationCenterRepository {
  /// my_notifications(): approvals, ✓ paid lines and members of my current
  /// groups.
  Future<List<ServerNotification>> fetch();

  /// Sets my profiles.notifications_seen_at to the server's now and returns
  /// it.
  Future<DateTime> markSeen();
}

class SupabaseNotificationCenterRepository
    implements NotificationCenterRepository {
  SupabaseNotificationCenterRepository(this._db);

  final SupabaseClient _db;

  @override
  Future<List<ServerNotification>> fetch() =>
      logErrors('NotificationCenterRepository.fetch', () async {
        final rows = await _db.rpc('my_notifications');
        return [
          for (final r in (rows as List).cast<Map<String, dynamic>>())
            ServerNotification.fromRow(r),
        ];
      });

  @override
  Future<DateTime> markSeen() =>
      logErrors('NotificationCenterRepository.markSeen', () async {
        final at = await _db.rpc('mark_notifications_seen');
        return DateTime.parse(at as String).toLocal();
      });
}
