import 'app_user.dart';

/// Why a sign-in / sign-up / sign-out failed. Screens turn it into a Turkish
/// message with authErrorMessage().
enum AuthFailureKind {
  invalidCredentials,
  emailInUse,
  weakPassword,
  emailNotConfirmed,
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
}
