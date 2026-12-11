/// Rules for the photo sent to scan-receipt. They match the receipts bucket
/// (0005_storage.sql: 5 MB, jpeg / png / webp) and the function's path check.
library;

/// Same limit as the receipts bucket.
const maxPhotoBytes = 5 * 1024 * 1024;

const _contentTypes = {
  'jpg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
};

/// "IMG_1.JPEG" → "jpg", "a.png" → "png"; null for anything the bucket
/// refuses ("photo.heic", no extension).
String? photoExtension(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot == path.length - 1) return null;
  final ext = path.substring(dot + 1).toLowerCase();
  final normalized = ext == 'jpeg' ? 'jpg' : ext;
  return _contentTypes.containsKey(normalized) ? normalized : null;
}

/// "jpg" → "image/jpeg" (for the Storage upload).
String photoContentType(String extension) =>
    _contentTypes[extension] ?? (throw ArgumentError.value(extension));

/// Where a photo is uploaded: "{user id}/{uuid}.jpg" inside the receipts
/// bucket. The first folder must be the user's id (Storage RLS and the
/// function both check it).
String receiptPhotoPath(String userId, String id, String extension) =>
    '$userId/$id.$extension';
