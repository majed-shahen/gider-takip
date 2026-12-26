import 'app_user.dart';

/// Why a sign-in / sign-up / sign-out failed. Screens turn it into a Turkish
/// message with authErrorMessage().
enum AuthFailureKind {
  invalidCredentials,
  emailInUse,
  weakPassword,
  emailNotConfirmed,

  /// The 6-digit code is wrong or expired (Supabase can't tell which).
  invalidCode,

  /// The new password equals the current one (password reset).
  samePassword,

  /// The built-in Supabase mailer refused the address (no custom SMTP).
  emailNotAuthorized,
  network,
  tooManyRequests,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.kind);

  final AuthFailureKind kind;

  @override
  String toString() => 'AuthFailure($kind)';
}

/// [user] is null when the account was created but the email must be
/// confirmed before signing in ("Confirm email" on in Supabase).
class SignUpResult {
  const SignUpResult(this.user);

  final AppUser? user;

  bool get needsEmailConfirmation => user == null;
}

/// Sign-in backend. The app uses SupabaseAuthRepository; tests use a fake,
/// so screens and providers never depend on Supabase directly.
///
/// Every method throws [AuthFailure] on error.
abstract class AuthRepository {
  /// The user of the stored session (restored at app start), or null.
  AppUser? get currentUser;

  /// Emits the user whenever the session changes (sign-in, sign-out,
  /// session expired). May repeat the same user, e.g. on token refresh.
  Stream<AppUser?> authStateChanges();

  Future<AppUser> signIn({required String email, required String password});

  /// [name] goes into the user metadata as display_name; the database
  /// trigger (0002_auth_profiles.sql) copies it into public.profiles.
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signOut();

  /// Confirms a new account with the 6-digit code from the "Confirm signup"
  /// email and signs it in.
  Future<AppUser> verifySignupCode({
    required String email,
    required String code,
  });

  /// Sends a new sign-up code to an unconfirmed [email].
  Future<void> resendSignupCode(String email);

  /// Sends a password reset code. Succeeds whether or not [email] has an
  /// account (Supabase doesn't reveal it).
  Future<void> sendPasswordResetCode(String email);

  /// Checks the reset code. On success there is a session (the user is
  /// signed in), so the new password can be set with [updatePassword].
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  });

  /// Sets the signed-in user's password and returns the user.
  Future<AppUser> updatePassword(String password);
}
