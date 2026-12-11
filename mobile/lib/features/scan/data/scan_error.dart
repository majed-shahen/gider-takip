import '../../../core/errors/error_messages.dart';

/// Why a receipt couldn't be scanned. Most come from the scan-receipt Edge
/// Function's `{"error": "<code>"}` answer (supabase/README.md).
enum ScanError {
  /// No connection / no answer.
  network,

  /// `daily_limit`: the user's scans for today are used up.
  dailyLimit,

  /// Over 5 MB (checked on the phone before uploading, and by the function).
  imageTooLarge,

  /// Not JPG / PNG / WebP (e.g. an iPhone HEIC photo).
  unsupportedImage,

  /// `model_timeout`: the model didn't answer in time.
  timeout,

  /// `not_signed_in`: the session expired.
  notSignedIn,

  /// Anything else: model error, an answer outside the contract...
  failed,
}

/// Thrown by ReceiptRepository.scan / uploadPhoto.
class ScanException implements Exception {
  const ScanException(this.error);

  final ScanError error;

  @override
  String toString() => 'ScanException($error)';
}

/// The Edge Function's error code → [ScanError].
ScanError scanErrorFromCode(String? code) => switch (code) {
  'daily_limit' => ScanError.dailyLimit,
  'image_too_large' => ScanError.imageTooLarge,
  'model_timeout' => ScanError.timeout,
  'not_signed_in' => ScanError.notSignedIn,
  _ => ScanError.failed,
};

/// Turkish message shown on the Fiş tara screen.
String scanErrorMessage(ScanError error) => switch (error) {
  ScanError.network => networkErrorMessage,
  ScanError.dailyLimit =>
    'Bugünkü tarama hakkın doldu. Yarın tekrar dene ya da gideri elle gir.',
  ScanError.imageTooLarge => 'Fotoğraf çok büyük (en fazla 5 MB).',
  ScanError.unsupportedImage =>
    'Bu fotoğraf biçimi desteklenmiyor. JPG ya da PNG seç.',
  ScanError.timeout || ScanError.failed => 'Fiş okunamadı, tekrar dene.',
  ScanError.notSignedIn => 'Oturumun sona erdi. Çıkış yapıp tekrar giriş yap.',
};
