import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/debug_log.dart';
import 'app_user.dart';
import 'auth_repository.dart';

/// [AuthRepository] on Supabase Auth. The session is stored on the device by
/// supabase_flutter and restored in Supabase.initialize (main.dart).
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth);

  final GoTrueClient _auth;

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() =>
      _auth.onAuthStateChange.map((state) => _toAppUser(state.session?.user));

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _auth.signInWithPassword(
        email: email,
        password: password,
      );
      final user = _toAppUser(response.user);
      if (user == null) throw const AuthFailure(AuthFailureKind.unknown);
      return user;
    } catch (error, stack) {
      // The real cause, before it becomes a Turkish message (debug only).
      logError('SupabaseAuthRepository', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _auth.signUp(
        email: email,
        password: password,
        data: {'display_name': name},
      );
      final user = response.user;
      // With "Confirm email" on, Supabase doesn't reveal that an email is
      // taken: it answers with a fake user that has no identities.
      if (user != null && (user.identities?.isEmpty ?? false)) {
        throw const AuthFailure(AuthFailureKind.emailInUse);
      }
      // No session = the email must be confirmed before signing in.
      if (response.session == null) return const SignUpResult(null);
      return SignUpResult(_toAppUser(user));
    } catch (error, stack) {
      // The real cause, before it becomes a Turkish message (debug only).
      logError('SupabaseAuthRepository', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      // Without network this throws and the stored session stays, so the
      // user stays signed in and sees "no internet" instead.
      await _auth.signOut();
    } catch (error, stack) {
      // The real cause, before it becomes a Turkish message (debug only).
      logError('SupabaseAuthRepository', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Future<AppUser> verifySignupCode({
    required String email,
    required String code,
  }) => _run(() async {
    final response = await _auth.verifyOTP(
      email: email,
      token: code,
      type: OtpType.signup,
    );
    final user = _toAppUser(response.user);
    if (user == null) throw const AuthFailure(AuthFailureKind.unknown);
    return user;
  });

  @override
  Future<void> resendSignupCode(String email) =>
      _run(() => _auth.resend(email: email, type: OtpType.signup));

  @override
  Future<void> sendPasswordResetCode(String email) =>
      _run(() => _auth.resetPasswordForEmail(email));

  @override
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) => _run(
    () => _auth.verifyOTP(email: email, token: code, type: OtpType.recovery),
  );

  @override
  Future<AppUser> updatePassword(String password) => _run(() async {
    final response = await _auth.updateUser(UserAttributes(password: password));
    final user = _toAppUser(response.user);
    if (user == null) throw const AuthFailure(AuthFailureKind.unknown);
    return user;
  });

  /// Runs [action] and turns any error into an [AuthFailure].
  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      // The real cause, before it becomes a Turkish message (debug only).
      logError('SupabaseAuthRepository', error, stack);
      throw mapAuthError(error);
    }
  }

  static AppUser? _toAppUser(User? user) =>
      user == null ? null : AppUser(id: user.id, email: user.email ?? '');
}

/// Turns anything Supabase Auth throws into an [AuthFailure].
/// Codes: https://supabase.com/docs/guides/auth/debugging/error-codes
AuthFailure mapAuthError(Object error) {
  if (error is AuthFailure) return error;

  // No connection / timeout. gotrue wraps network errors in
  // AuthRetryableFetchException; the others are a safety net.
  if (error is AuthRetryableFetchException ||
      error is SocketException ||
      (error is AuthUnknownException &&
          error.originalError is SocketException)) {
    return const AuthFailure(AuthFailureKind.network);
  }

  if (error is AuthWeakPasswordException) {
    return const AuthFailure(AuthFailureKind.weakPassword);
  }

  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return const AuthFailure(AuthFailureKind.invalidCredentials);
      case 'user_already_exists':
      case 'email_exists':
        return const AuthFailure(AuthFailureKind.emailInUse);
      case 'weak_password':
        return const AuthFailure(AuthFailureKind.weakPassword);
      case 'email_not_confirmed':
        return const AuthFailure(AuthFailureKind.emailNotConfirmed);
      // Supabase answers a wrong code and an expired code the same way.
      case 'otp_expired':
        return const AuthFailure(AuthFailureKind.invalidCode);
      case 'same_password':
        return const AuthFailure(AuthFailureKind.samePassword);
      case 'email_address_not_authorized':
        return const AuthFailure(AuthFailureKind.emailNotAuthorized);
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return const AuthFailure(AuthFailureKind.tooManyRequests);
    }
    if (error.statusCode == '429') {
      return const AuthFailure(AuthFailureKind.tooManyRequests);
    }
  }

  return const AuthFailure(AuthFailureKind.unknown);
}
