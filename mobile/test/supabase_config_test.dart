import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/config/supabase_config.dart';

/// A fake old-style (JWT) key whose payload has the given role.
String _jwtWithRole(String role) {
  String part(Map<String, Object> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'role': role})}.signature';
}

void main() {
  const url = 'https://abc.supabase.co';

  test('reads the URL and the publishable key', () {
    final config = SupabaseConfig.fromEnv({
      'SUPABASE_URL': ' $url ',
      'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_123',
    });
    expect(config.url, url);
    expect(config.publishableKey, 'sb_publishable_123');
  });

  test('missing or empty values are rejected', () {
    expect(() => SupabaseConfig.fromEnv({}), throwsStateError);
    expect(
      () => SupabaseConfig.fromEnv({
        'SUPABASE_URL': url,
        'SUPABASE_PUBLISHABLE_KEY': '',
      }),
      throwsStateError,
    );
  });

  test('a secret key is refused', () {
    expect(
      () => SupabaseConfig.fromEnv({
        'SUPABASE_URL': url,
        'SUPABASE_PUBLISHABLE_KEY': 'sb_secret_abc',
      }),
      throwsStateError,
    );
    expect(
      () => SupabaseConfig.fromEnv({
        'SUPABASE_URL': url,
        'SUPABASE_PUBLISHABLE_KEY': _jwtWithRole('service_role'),
      }),
      throwsStateError,
    );
  });

  test('an old-style anon key is accepted', () {
    final key = _jwtWithRole('anon');
    expect(
      SupabaseConfig.fromEnv({
        'SUPABASE_URL': url,
        'SUPABASE_PUBLISHABLE_KEY': key,
      }).publishableKey,
      key,
    );
  });
}
