import 'dart:convert';

/// Supabase connection settings, read from mobile/.env (see .env.example).
///
/// Only the publishable key is allowed. It is meant to be shipped inside the
/// app: Row Level Security decides what each user may see. A secret /
/// service_role key skips RLS and must never be in the app, so [fromEnv]
/// refuses one.
class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.publishableKey});

  final String url;
  final String publishableKey;

  /// Reads SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY from [env]
  /// (dotenv.env). Throws a [StateError] with a clear message if a value is
  /// missing or the key is a secret key.
  factory SupabaseConfig.fromEnv(Map<String, String> env) {
    final url = env['SUPABASE_URL']?.trim() ?? '';
    final key = env['SUPABASE_PUBLISHABLE_KEY']?.trim() ?? '';

    if (url.isEmpty || key.isEmpty) {
      throw StateError(
        'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY must be set in mobile/.env '
        '(copy mobile/.env.example).',
      );
    }
    if (_isSecretKey(key)) {
      throw StateError(
        'mobile/.env contains a secret / service_role key. Use the '
        'publishable key (Project Settings → API Keys); a secret key skips '
        'Row Level Security and must never be in the app.',
      );
    }
    return SupabaseConfig(url: url, publishableKey: key);
  }

  /// New-style secret keys start with "sb_secret_". Old-style keys are JWTs;
  /// the service_role one says so in its payload.
  static bool _isSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;

    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final role = (jsonDecode(payload) as Map<String, dynamic>)['role'];
      return role == 'service_role';
    } on FormatException {
      return false;
    }
  }
}
