import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mobile/features/auth/data/auth_error_messages.dart';
import 'package:mobile/features/auth/data/auth_repository.dart';
import 'package:mobile/features/auth/data/supabase_auth_repository.dart';

void main() {
  group('mapAuthError (Supabase error → kind)', () {
    AuthFailureKind kindOf(Object error) => mapAuthError(error).kind;

    test('error codes', () {
      expect(
        kindOf(
          const AuthApiException(
            'Invalid login credentials',
            statusCode: '400',
            code: 'invalid_credentials',
          ),
        ),
        AuthFailureKind.invalidCredentials,
      );
      expect(
        kindOf(
          const AuthApiException(
            'User already registered',
            statusCode: '422',
            code: 'user_already_exists',
          ),
        ),
        AuthFailureKind.emailInUse,
      );
      expect(
        kindOf(const AuthApiException('exists', code: 'email_exists')),
        AuthFailureKind.emailInUse,
      );
      expect(
        kindOf(
          const AuthApiException(
            'Email not confirmed',
            code: 'email_not_confirmed',
          ),
        ),
        AuthFailureKind.emailNotConfirmed,
      );
      expect(
        kindOf(
          const AuthApiException(
            'Token has expired or is invalid',
            statusCode: '403',
            code: 'otp_expired',
          ),
        ),
        AuthFailureKind.invalidCode,
      );
      expect(
        kindOf(const AuthApiException('same', code: 'same_password')),
        AuthFailureKind.samePassword,
      );
      expect(
        kindOf(
          const AuthApiException('no', code: 'email_address_not_authorized'),
        ),
        AuthFailureKind.emailNotAuthorized,
      );
      expect(
        kindOf(
          const AuthApiException('slow down', code: 'over_request_rate_limit'),
        ),
        AuthFailureKind.tooManyRequests,
      );
      expect(
        kindOf(const AuthApiException('slow down', statusCode: '429')),
        AuthFailureKind.tooManyRequests,
      );
    });

    test('weak password', () {
      expect(
        kindOf(
          AuthWeakPasswordException(
            message: 'weak',
            statusCode: '422',
            reasons: const ['length'],
          ),
        ),
        AuthFailureKind.weakPassword,
      );
    });

    test('no internet', () {
      expect(kindOf(AuthRetryableFetchException()), AuthFailureKind.network);
      expect(
        kindOf(const SocketException('no route')),
        AuthFailureKind.network,
      );
    });

    test('anything else is unknown; AuthFailure passes through', () {
      expect(
        kindOf(const AuthApiException('?', code: 'something_new')),
        AuthFailureKind.unknown,
      );
      expect(kindOf(StateError('?')), AuthFailureKind.unknown);
      expect(
        kindOf(const AuthFailure(AuthFailureKind.emailInUse)),
        AuthFailureKind.emailInUse,
      );
    });
  });

  test('every kind has a Turkish message', () {
    for (final kind in AuthFailureKind.values) {
      expect(authErrorMessage(kind), isNotEmpty, reason: kind.name);
    }
    expect(
      authErrorMessage(AuthFailureKind.invalidCredentials),
      'E-posta veya şifre hatalı.',
    );
  });
}
