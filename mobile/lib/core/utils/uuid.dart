import 'dart:math';

final _random = Random.secure();

/// A random UUID (version 4), e.g. "3f2b8c1e-9a4d-4f6b-8e2a-1c5d7b9e0f12".
///
/// Used when the app must know a row's id before saving it: a receipt's
/// photo is uploaded to `{user_id}/{receipt_id}.jpg` before the receipt row
/// exists. Random.secure() is the platform's cryptographic generator.
String newUuidV4() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant

  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}
