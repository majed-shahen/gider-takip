import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/uuid.dart';
import 'receipt_math.dart';
import 'saved_receipt.dart';
import 'scan_answer.dart';
import 'scan_error.dart';
import 'scan_photo.dart';
import 'scanned_receipt.dart';

/// Receipt photos, the scan-receipt Edge Function and saving a reviewed
/// receipt. The app uses [SupabaseReceiptRepository]; tests use a fake.
abstract class ReceiptRepository {
  /// Uploads the photo to the receipts bucket and returns its path
  /// ("{user id}/{uuid}.jpg").
  Future<String> uploadPhoto(String userId, Uint8List bytes, String extension);

  /// Asks scan-receipt to read the uploaded photo: a receipt or a utility
  /// bill (task 32). Throws [ScanException].
  Future<ScanAnswer> scan(String imagePath);

  /// Deletes a photo that won't be kept. Never throws: a leftover file is
  /// harmless (it's in the user's own private folder).
  Future<void> deletePhoto(String imagePath);

  /// The uploaded photo's bytes, to show an open review again after Android
  /// killed the app (task 49). Throws when it can't be downloaded.
  Future<Uint8List> downloadPhoto(String imagePath);

  /// Saves the reviewed receipt, its items, the personal expense (Ben
  /// items) and the group expense of [groupId] (Ortak items, split equally)
  /// in one transaction (save_receipt, 0011). Returns the personal expense
  /// id, or the group one when every item is Ortak. Saving the same
  /// [receiptId] again returns the same expense (safe to retry).
  ///
  /// [countedAt] ("Bu aya kaydet", task 41): the expenses get this date
  /// instead of the printed one, which stays on the receipt itself.
  /// [sharedLabel] ("Ortak kısım adı", task 42) names the Ortak part in
  /// the Hesap defteri. [paidBy] ("Ödeyen", task 44): another member of
  /// [groupId] who paid; then every item goes into one group expense paid
  /// by them, and nothing is personal.
  Future<String> save({
    required String receiptId,
    required ScannedReceipt receipt,
    required String imagePath,
    String? groupId,
    DateTime? countedAt,
    String? sharedLabel,
    String? paidBy,
  });

  /// A saved receipt with its items, for the receipt detail. Also works for
  /// the "Ortak" part of another member's receipt (RLS, 0007).
  Future<SavedReceipt> fetchReceipt(String receiptId);

  /// A short-lived link to the photo in the private bucket, or null when it
  /// can't be made (e.g. another member's photo, or offline). Never throws.
  Future<String?> photoUrl(String imagePath);
}

/// How long a photo link works: just long enough to show it.
const receiptPhotoUrlLifetime = Duration(minutes: 5);

class SupabaseReceiptRepository implements ReceiptRepository {
  SupabaseReceiptRepository(this._db);

  final SupabaseClient _db;

  static const _bucket = 'receipts';
  static const _function = 'scan-receipt';

  @override
  Future<String> uploadPhoto(
    String userId,
    Uint8List bytes,
    String extension,
  ) => logErrors('ReceiptRepository.uploadPhoto', () async {
    final path = receiptPhotoPath(userId, newUuidV4(), extension);
    try {
      await _db.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: photoContentType(extension)),
          );
    } catch (error) {
      throw ScanException(
        isNetworkError(error) ? ScanError.network : ScanError.failed,
      );
    }
    return path;
  });

  @override
  Future<ScanAnswer> scan(String imagePath) =>
      logErrors('ReceiptRepository.scan', () async {
        final Object? data;
        try {
          final response = await _db.functions.invoke(
            _function,
            body: {'image_path': imagePath},
          );
          data = response.data;
        } on FunctionException catch (error) {
          throw ScanException(scanErrorFromCode(functionErrorCode(error)));
        } catch (error) {
          throw ScanException(
            isNetworkError(error) ? ScanError.network : ScanError.failed,
          );
        }
        return parseScanDocument(data);
      });

  @override
  Future<void> deletePhoto(String imagePath) async {
    try {
      await _db.storage.from(_bucket).remove([imagePath]);
    } catch (error, stack) {
      logError('ReceiptRepository.deletePhoto', error, stack);
    }
  }

  @override
  Future<Uint8List> downloadPhoto(String imagePath) => logErrors(
    'ReceiptRepository.downloadPhoto',
    () => _db.storage.from(_bucket).download(imagePath),
  );

  @override
  Future<String> save({
    required String receiptId,
    required ScannedReceipt receipt,
    required String imagePath,
    String? groupId,
    DateTime? countedAt,
    String? sharedLabel,
    String? paidBy,
  }) => logErrors('ReceiptRepository.save', () async {
    final id = await _db.rpc(
      'save_receipt',
      params: saveReceiptParams(
        receiptId: receiptId,
        receipt: receipt,
        imagePath: imagePath,
        groupId: groupId,
        countedAt: countedAt,
        sharedLabel: sharedLabel,
        paidBy: paidBy,
      ),
    );
    // save_receipt dates the receipt and its expenses alike; the receipt
    // gets its printed date back (RLS "receipts: update own"). Two calls,
    // not one transaction: if this one fails, everything is saved and only
    // Fiş detail shows the counted date.
    final printed = receipt.purchasedAt;
    if (countedAt != null && printed != null) {
      await _db
          .from('receipts')
          .update({'purchased_at': printed.toUtc().toIso8601String()})
          .eq('id', receiptId);
    }
    return id as String;
  });

  @override
  Future<SavedReceipt> fetchReceipt(String receiptId) =>
      logErrors('ReceiptRepository.fetchReceipt', () async {
        final row = await _db
            .from('receipts')
            .select(
              'merchant_name, purchased_at, total_kurus, discount_kurus, '
              'image_path, '
              'expenses(badge, group_id, user_id, expense_shares(user_id, share_kurus)), '
              'receipt_items(position, name, quantity, total_kurus, '
              'is_shared, shared_with, $categoryEmbed)',
            )
            .eq('id', receiptId)
            .single();
        return savedReceiptFromRow(row);
      });

  @override
  Future<String?> photoUrl(String imagePath) async {
    try {
      return await _db.storage
          .from(_bucket)
          .createSignedUrl(imagePath, receiptPhotoUrlLifetime.inSeconds);
    } catch (error, stack) {
      logError('ReceiptRepository.photoUrl', error, stack);
      return null;
    }
  }
}

/// The `{"error": "<code>"}` of a failed function call, if there is one.
String? functionErrorCode(FunctionException error) {
  final details = error.details;
  if (details is Map && details['error'] is String) {
    return details['error'] as String;
  }
  return null;
}

/// The function's 200 answer → [ScannedReceipt]. An answer outside the
/// contract counts as a failed scan.
ScannedReceipt parseScanAnswer(Object? data) {
  try {
    return ScannedReceipt.fromJson((data as Map).cast<String, dynamic>());
  } on Object {
    throw const ScanException(ScanError.failed);
  }
}

/// The save_receipt arguments (0010, and p_group_id from 0011).
Map<String, Object?> saveReceiptParams({
  required String receiptId,
  required ScannedReceipt receipt,
  required String imagePath,
  String? groupId,
  DateTime? countedAt,
  String? sharedLabel,
  String? paidBy,
}) => {
  'p_id': receiptId,
  'p_merchant': receipt.merchant,
  'p_badge': receipt.badge,
  // Null → the database uses the save time (ScanWarning.dateMissing).
  // countedAt: "Bu aya kaydet" (task 41), the expenses count on that day.
  'p_purchased_at': (countedAt ?? receipt.purchasedAt)
      ?.toUtc()
      .toIso8601String(),
  'p_total_kurus': receipt.totalKurus,
  'p_discount_kurus': receipt.discountKurus,
  'p_image_path': imagePath,
  'p_ai_model': receipt.model,
  'p_items': receiptItemRows(receipt.items),
  // The group the "Ortak" items go to; null when every item is "Ben".
  'p_group_id': groupId,
  // "Ortak kısım adı" (0022); empty → none.
  'p_shared_label': sharedLabel == null || sharedLabel.trim().isEmpty
      ? null
      : sharedLabel.trim(),
  // "Ödeyen" (0023); null = I paid.
  'p_paid_by': paidBy,
};
