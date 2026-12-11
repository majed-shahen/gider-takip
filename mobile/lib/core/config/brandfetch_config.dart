import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Brandfetch Logo API Client ID, from BRANDFETCH_CLIENT_ID in mobile/.env.
///
/// The Client ID is public by design (it is part of every logo URL); it is
/// not a Brandfetch API key, which the app never uses. Null means "no logos":
/// every merchant keeps its text badge. main.dart overrides this; tests leave
/// it null, so they never touch the network.
final brandfetchClientIdProvider = Provider<String?>((ref) => null);

/// Reads the Client ID from [env] (dotenv.env); null when missing or empty.
String? brandfetchClientIdFromEnv(Map<String, String> env) {
  final id = env['BRANDFETCH_CLIENT_ID']?.trim() ?? '';
  return id.isEmpty ? null : id;
}

/// URL of [domain]'s square brand icon at [px]×[px] pixels.
///
/// `fallback/404` makes the CDN answer 404 when it has no icon, instead of
/// a placeholder picture, so the widget shows our own text badge.
/// Brandfetch's terms allow hotlinking only (no storing), so the image is
/// kept in Flutter's in-memory image cache, never on disk.
String brandfetchLogoUrl(String domain, String clientId, {required int px}) =>
    Uri.https(
      'cdn.brandfetch.io',
      '/domain/$domain/w/$px/h/$px/fallback/404/icon',
      {'c': clientId},
    ).toString();
