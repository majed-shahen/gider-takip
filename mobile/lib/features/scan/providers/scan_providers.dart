import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/utils/uuid.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bills/data/bill.dart';
import '../../bills/providers/bills_providers.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/providers/groups_providers.dart';
import '../data/bill_draft.dart';
import '../data/receipt_draft.dart';
import '../data/receipt_repository.dart';
import '../data/saved_receipt.dart';
import '../data/scan_answer.dart';
import '../data/scan_error.dart';
import '../data/scan_photo.dart';
import '../data/scan_switch.dart';
import '../data/scanned_bill.dart';
import '../data/scanned_receipt.dart';

/// Where receipts go. Tests override this with a fake.
final receiptRepositoryProvider = Provider<ReceiptRepository>(
  (ref) => SupabaseReceiptRepository(Supabase.instance.client),
);

/// Lists the phone's cameras; called each time Fiş tara opens the camera.
/// Tests override it (there is no camera in tests).
final cameraListProvider = Provider<Future<List<CameraDescription>> Function()>(
  (ref) => availableCameras,
);

/// Where a receipt scan is.
sealed class ScanState {
  const ScanState();
}

/// Nothing sent yet: the camera is ready.
class ScanIdle extends ScanState {
  const ScanIdle();
}

/// While a photo is being read or reviewed, the camera is off and Fiş tara
/// shows [photo] as a still image.
sealed class ScanWithPhoto extends ScanState {
  const ScanWithPhoto(this.photo);

  /// The photo as taken / picked (JPG, PNG or WebP bytes).
  final Uint8List photo;
}

/// Uploading the photo and waiting for the model ("Fiş okunuyor…").
class ScanReading extends ScanWithPhoto {
  const ScanReading(super.photo);
}

/// Read, waiting for the user's review: a receipt ([ScanFound]) or a
/// utility bill ([BillFound]). The photo stays at [imagePath] in Storage
/// and is saved with it (deleted if the review is left without saving).
sealed class ScanToReview extends ScanWithPhoto {
  const ScanToReview(this.imagePath, super.photo);

  final String imagePath;
}

/// Read: Tarama Sonucu shows [receipt].
class ScanFound extends ScanToReview {
  const ScanFound(this.receipt, super.imagePath, super.photo, this.receiptId);

  final ScannedReceipt receipt;

  /// The receipt's id, made once per scan: saving again after a lost answer
  /// sends the same id, and save_receipt returns the same expense.
  final String receiptId;
}

/// Read as a utility bill (task 32): "Faturayı kontrol et" shows [bill].
class BillFound extends ScanToReview {
  const BillFound(this.bill, super.imagePath, super.photo, this.billId);

  final ScannedBill bill;

  /// The bill's id, made once per scan: saving again after a lost answer
  /// sends the same id and finds the same bill (no second one).
  final String billId;
}

/// The bill is saved (unpaid, in Faturalar) with the photo as proof.
class BillSaved extends ScanWithPhoto {
  const BillSaved(super.photo, this.bill);

  final Bill bill;
}

/// Saved: the expense exists and the photo belongs to the receipt (it must
/// not be deleted when the screens close).
class ScanSaved extends ScanWithPhoto {
  const ScanSaved(
    super.photo, {
    required this.itemCount,
    required this.paidKurus,
  });

  final int itemCount;

  /// The expense amount (items − discount).
  final int paidKurus;
}

/// An open review comes back after Android killed the app (task 49): the
/// photo is downloaded again. Fiş tara shows it like [ScanReading].
class ScanRestoring extends ScanState {
  const ScanRestoring();
}

/// What Fiş tara asks Android to keep while a review is open (task 49):
/// the scan as the function answered it, without the user's edits. Small
/// (a few KB of JSON); the photo stays in Storage.
class PendingScan {
  const PendingScan({
    required this.imagePath,
    required this.id,
    required this.answer,
  });

  factory PendingScan.fromJson(Map<String, dynamic> json) => PendingScan(
    imagePath: json['imagePath'] as String,
    id: json['id'] as String,
    answer: (json['answer'] as Map).cast<String, dynamic>(),
  );

  final String imagePath;

  /// The receipt / bill id of the scan, so a save after the restore is
  /// still safe to retry (the same id).
  final String id;

  /// The scan-receipt function's JSON.
  final Map<String, dynamic> answer;

  Map<String, dynamic> toJson() => {
    'imagePath': imagePath,
    'id': id,
    'answer': answer,
  };
}

/// The model answered, but there is nothing to review: the photo was
/// unreadable or isn't a receipt ([status] is never ok). Photo deleted.
class ScanRejected extends ScanState {
  const ScanRejected(this.status);

  final ScanStatus status;
}

/// The scan didn't work. Photo deleted. [canRetry]: the same photo can be
/// sent again (not for a full daily limit or a photo the app refuses).
class ScanFailed extends ScanState {
  const ScanFailed(this.error, {this.canRetry = false});

  final ScanError error;
  final bool canRetry;
}

/// Turkish message for a rejected photo.
String scanRejectedMessage(ScanStatus status) => switch (status) {
  ScanStatus.notReceipt => 'Bu bir fiş ya da fatura gibi görünmüyor.',
  _ => 'Okunamadı. Fişi ya da faturayı düz tut, ışığı artır ve tekrar çek.',
};

/// Sends a photo through scan-receipt: checks it on the phone, uploads it,
/// waits for the answer. Reset on every sign-in / sign-out.
class ScanController extends Notifier<ScanState> {
  ReceiptRepository get _repo => ref.read(receiptRepositoryProvider);

  /// The last photo sent, for "Tekrar dene".
  ({Uint8List bytes, String? extension})? _lastPhoto;

  /// Bumped on every reset, so the answer of a scan started before a reset
  /// (sign-out, screen closed) is ignored.
  int _generation = 0;

  @override
  ScanState build() {
    ref.watch(userSessionProvider);
    _generation++;
    _lastPhoto = null;
    _pending = null;
    return const ScanIdle();
  }

  /// Sends the photo. [extension] comes from [photoExtension] (null = a
  /// format the app can't send). Ignored while a scan is running.
  Future<void> scanPhoto(Uint8List bytes, String? extension) async {
    if (state is ScanReading) return;
    _lastPhoto = (bytes: bytes, extension: extension);

    if (extension == null) {
      state = const ScanFailed(ScanError.unsupportedImage);
      return;
    }
    if (bytes.length > maxPhotoBytes) {
      state = const ScanFailed(ScanError.imageTooLarge);
      return;
    }
    final userId = ref.read(authProvider)?.id;
    if (userId == null) {
      state = const ScanFailed(ScanError.notSignedIn);
      return;
    }

    // The answer is dropped when the screen closed (provider disposed), the
    // user signed out or changed (the rebuild that follows a sign-out is
    // scheduled, so the user id is checked too), or reset() was called.
    final repo = _repo;
    final scanRef = ref;
    final generation = _generation;
    bool stale() =>
        !scanRef.mounted ||
        generation != _generation ||
        scanRef.read(authProvider)?.id != userId;

    state = ScanReading(bytes);
    String? path;
    try {
      path = await repo.uploadPhoto(userId, bytes, extension);
      final answer = await repo.scan(path);
      if (stale()) {
        await repo.deletePhoto(path);
        return;
      }
      switch (answer) {
        case BillAnswer(:final bill, :final json):
          final id = newUuidV4();
          _keep(path, id, json);
          state = BillFound(bill, path, bytes, id);
        case ReceiptAnswer(:final receipt, :final json)
            when receipt.status == ScanStatus.ok:
          final id = newUuidV4();
          _keep(path, id, json);
          state = ScanFound(receipt, path, bytes, id);
        case ReceiptAnswer(:final receipt):
          await repo.deletePhoto(path);
          state = ScanRejected(receipt.status);
      }
    } catch (error) {
      if (path != null) await repo.deletePhoto(path);
      if (stale()) return;
      final scanError = switch (error) {
        final ScanException e => e.error,
        _ when isNetworkError(error) => ScanError.network,
        _ => ScanError.failed,
      };
      state = ScanFailed(scanError, canRetry: _retryable(scanError));
    }
  }

  /// Sends the last photo again (after a failed scan).
  Future<void> retry() async {
    final photo = _lastPhoto;
    if (photo == null) return;
    await scanPhoto(photo.bytes, photo.extension);
  }

  /// Saves the reviewed receipt (Tarama Sonucu → Kaydet) and reloads the
  /// expenses so Home shows it. The "Ortak" items go to [groupId] (needed
  /// when there are any). Throws if it couldn't be saved; the state then
  /// stays [ScanFound] and Kaydet can be tapped again.
  ///
  /// [countedAt]: "Bu aya kaydet" (task 41), [sharedLabel]: "Ortak kısım
  /// adı" (task 42), [paidBy]: another member of [groupId] paid (task 44),
  /// see ReceiptRepository.save.
  Future<void> save(
    ReceiptDraft draft, {
    String? groupId,
    DateTime? countedAt,
    String? sharedLabel,
    String? paidBy,
  }) async {
    final found = state;
    if (found is! ScanFound) return;
    // Another payer: the whole receipt goes to the group.
    final shared = draft.hasShared || paidBy != null;
    await _repo.save(
      receiptId: found.receiptId,
      receipt: draft.toReceipt(),
      imagePath: found.imagePath,
      groupId: shared ? groupId : null,
      countedAt: countedAt,
      sharedLabel: shared ? sharedLabel : null,
      paidBy: paidBy,
    );
    if (!ref.mounted) return;
    state = ScanSaved(
      found.photo,
      itemCount: draft.items.length,
      paidKurus: draft.paidKurus,
    );
    ref.invalidate(expensesProvider);
    // The group's balances changed.
    if (shared) ref.invalidate(myGroupsProvider);
  }

  /// "Fatura mı?" on Tarama Sonucu: review [receipt] (the current, maybe
  /// corrected, one) as a bill instead. Same photo, no new scan.
  void switchToBill(ScannedReceipt receipt) {
    final found = state;
    if (found is! ScanFound) return;
    state = BillFound(
      billFromReceipt(receipt),
      found.imagePath,
      found.photo,
      newUuidV4(),
    );
  }

  /// "Fiş mi?" on Faturayı kontrol et: review [bill] as a receipt instead.
  void switchToReceipt(ScannedBill bill) {
    final found = state;
    if (found is! BillFound) return;
    state = ScanFound(
      receiptFromBill(bill),
      found.imagePath,
      found.photo,
      newUuidV4(),
    );
  }

  /// Saves the reviewed bill as an unpaid bill (personal, or of [groupId])
  /// with the photo as proof. Throws if it couldn't be saved; the state then
  /// stays [BillFound] and Kaydet can be tapped again (same id).
  Future<Bill> saveBill(BillDraft draft, {String? groupId}) async {
    final found = state;
    if (found is! BillFound) throw StateError('No bill to save');
    final bill = draft.toBill(
      id: found.billId,
      imagePath: found.imagePath,
      groupId: groupId,
    );
    await ref.read(billsProvider.notifier).add(bill);
    if (ref.mounted) state = BillSaved(found.photo, bill);
    return bill;
  }

  /// The user came back from the review without saving: the photo isn't
  /// needed any more.
  Future<void> discardFound() async {
    final found = state;
    if (found is! ScanToReview) return;
    reset();
    await _repo.deletePhoto(found.imagePath);
  }

  /// Back to the camera; any scan still running is ignored.
  void reset() {
    _generation++;
    _lastPhoto = null;
    _pending = null;
    state = const ScanIdle();
  }

  // --- After Android killed the app (task 49) --------------------------------

  /// The scan under review as the function answered it; Fiş tara saves it
  /// with Android's state. Null when no review is open.
  PendingScan? get pending => state is ScanToReview ? _pending : null;
  PendingScan? _pending;

  void _keep(String imagePath, String id, Map<String, dynamic>? answer) {
    _pending = answer == null
        ? null
        : PendingScan(imagePath: imagePath, id: id, answer: answer);
  }

  /// Opens the review of [saved] again: downloads the photo and reads the
  /// function's answer again (no new scan, no edits). If the photo can't be
  /// downloaded (offline, deleted), the photo is deleted and the scan fails.
  Future<void> restore(PendingScan saved) async {
    if (state is! ScanIdle) return;
    final generation = _generation;
    state = const ScanRestoring();
    try {
      final bytes = await _repo.downloadPhoto(saved.imagePath);
      final answer = parseScanDocument(saved.answer);
      if (!ref.mounted || generation != _generation) return;
      _pending = saved;
      state = switch (answer) {
        BillAnswer(:final bill) => BillFound(
          bill,
          saved.imagePath,
          bytes,
          saved.id,
        ),
        ReceiptAnswer(:final receipt) => ScanFound(
          receipt,
          saved.imagePath,
          bytes,
          saved.id,
        ),
      };
    } catch (_) {
      await _repo.deletePhoto(saved.imagePath);
      if (!ref.mounted || generation != _generation) return;
      state = const ScanFailed(ScanError.failed);
    }
  }

  static bool _retryable(ScanError error) => switch (error) {
    ScanError.network || ScanError.timeout || ScanError.failed => true,
    _ => false,
  };
}

/// Lives while Fiş tara (and Tarama Sonucu on top of it) is open.
final scanControllerProvider =
    NotifierProvider.autoDispose<ScanController, ScanState>(ScanController.new);

/// A saved receipt with its items, for the receipt detail (Geçmiş → tap a
/// receipt). Loaded when the screen opens, dropped when it closes.
final savedReceiptProvider = FutureProvider.autoDispose
    .family<SavedReceipt, String>((ref, receiptId) {
      // A different user (sign-out / sign-in) never sees a cached receipt.
      ref.watch(userSessionProvider);
      return ref.read(receiptRepositoryProvider).fetchReceipt(receiptId);
    });

/// A short-lived link to a saved receipt photo, or null (no photo, not
/// allowed, offline): then the detail simply shows no photo.
final receiptPhotoUrlProvider = FutureProvider.autoDispose
    .family<String?, String>(
      (ref, imagePath) =>
          ref.read(receiptRepositoryProvider).photoUrl(imagePath),
    );
