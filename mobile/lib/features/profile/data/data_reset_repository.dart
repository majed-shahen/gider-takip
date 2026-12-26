import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/debug_log.dart';
import '../../../core/l10n/l10n.dart';

/// The two reset buttons in Profil (migration 0014). The account (login,
/// name) always stays, and so does the daily scan log (receipt_scans).
abstract class DataResetRepository {
  /// "Harcamalarımı sıfırla": deletes my personal data (expenses, bills,
  /// recurring items, budget limits, receipts and their photos) and sets
  /// my income to 0. Group data is not touched; a receipt linked to a group
  /// expense keeps its Ortak side.
  Future<void> resetPersonalData();

  /// "Her şeyi sıfırla": the same, then leaves every group. Throws
  /// [SettleBeforeReset] while my balance in a group isn't 0.
  Future<void> resetEverything();
}

/// Resetting everything is refused while the balance in [groupName] isn't 0.
class SettleBeforeReset implements Exception {
  const SettleBeforeReset(this.groupName);

  final String groupName;

  @override
  String toString() => settleBeforeResetMessage(groupName);
}

String settleBeforeResetMessage(String groupName) =>
    currentL10n.resetSettleFirst(groupName);

/// Task 44b: refused while something waits for approval in [groupName].
class PendingApprovalsBeforeReset implements Exception {
  const PendingApprovalsBeforeReset(this.groupName);

  final String groupName;

  @override
  String toString() => pendingApprovalsBeforeResetMessage(groupName);
}

String pendingApprovalsBeforeResetMessage(String groupName) =>
    currentL10n.resetPendingApprovalsFirst(groupName);

/// [SettleBeforeReset] / [PendingApprovalsBeforeReset] for the function's
/// 'settle_before_reset' / 'pending_approvals_before_leaving' error (its
/// detail is the group's name); [error] itself for anything else.
Object resetErrorFrom(Object error) {
  if (error is! PostgrestException) return error;
  final details = error.details;
  final group = details is String ? details : '';
  return switch (error.message.trim()) {
    'settle_before_reset' => SettleBeforeReset(group),
    'pending_approvals_before_leaving' => PendingApprovalsBeforeReset(group),
    _ => error,
  };
}

class SupabaseDataResetRepository implements DataResetRepository {
  SupabaseDataResetRepository(this._db);

  final SupabaseClient _db;

  static const _bucket = 'receipts';
  static const _batch = 100;

  @override
  Future<void> resetPersonalData() => _reset('reset_personal_data');

  @override
  Future<void> resetEverything() => _reset('reset_everything');

  /// Runs the reset function (one transaction on the server), then deletes
  /// the photos it returned.
  Future<void> _reset(String function) async {
    final List<dynamic> paths;
    try {
      paths = await logErrors(
        'DataResetRepository.$function',
        () async => (await _db.rpc(function)) as List<dynamic>? ?? const [],
      );
    } catch (error) {
      throw resetErrorFrom(error);
    }
    await _deletePhotos(paths.cast<String>());
  }

  /// Photos are deleted through the Storage API as the user, after the
  /// database is already reset: SQL can't delete the files themselves, and
  /// the "owner deletes" policy (0005) limits this to my own folder. If it
  /// fails (no internet), the photos stay in my private folder, which no one
  /// else can read; the reset itself has already succeeded.
  Future<void> _deletePhotos(List<String> paths) async {
    try {
      // In batches: one Storage request takes a limited number of paths.
      for (var i = 0; i < paths.length; i += _batch) {
        final end = i + _batch < paths.length ? i + _batch : paths.length;
        await _db.storage.from(_bucket).remove(paths.sublist(i, end));
      }
    } catch (error, stack) {
      logError('DataResetRepository.deletePhotos', error, stack);
    }
  }
}
