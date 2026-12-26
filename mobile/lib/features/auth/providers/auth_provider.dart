import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/app_user.dart';
import '../data/auth_repository.dart';
import '../data/supabase_auth_repository.dart';

/// The sign-in backend. Tests override this with a fake (no network).
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(Supabase.instance.client.auth),
);

/// The signed-in user, or null when signed out.
///
/// Starts from the stored session (so the user stays signed in after a
/// restart) and follows the backend's auth events, so the router guard
/// (which listens to this provider) reacts to sign-in, sign-out and an
/// expired session. Methods throw [AuthFailure].
class AuthNotifier extends Notifier<AppUser?> {
  /// Counts sign-ins; each one gets a new AppUser.sessionId.
  int _sessions = 0;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AppUser? build() {
    final repo = ref.watch(authRepositoryProvider);
    final subscription = repo.authStateChanges().listen(_setUser);
    ref.onDispose(subscription.cancel);
    return _newSession(repo.currentUser);
  }

  /// True between a verified reset code and the new password (Şifremi
  /// unuttum). Supabase is already signed in then, but the app must not
  /// open Home before the password is changed, so auth events are ignored.
  bool _recovering = false;

  /// Changes state only when a different user (or nobody) is signed in.
  /// Token refreshes repeat the same user and must not reset the data.
  void _setUser(AppUser? user) {
    if (_recovering) return;
    if (user?.id == state?.id) return;
    state = _newSession(user);
  }

  AppUser? _newSession(AppUser? user) => user?.withSession(++_sessions);

  Future<void> signIn({required String email, required String password}) async {
    // Set the state from the result right away, so the screen's
    // context.go(home) never runs before the guard knows we're signed in.
    _setUser(await _repo.signIn(email: email, password: password));
  }

  /// Returns whether the email must be confirmed before signing in.
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await _repo.signUp(
      name: name,
      email: email,
      password: password,
    );
    if (result.user != null) _setUser(result.user);
    return result;
  }

  Future<void> signOut() async {
    await _repo.signOut();
    _setUser(null);
  }

  /// Confirms the account with the emailed code and signs in.
  Future<void> verifySignupCode({
    required String email,
    required String code,
  }) async {
    _setUser(await _repo.verifySignupCode(email: email, code: code));
  }

  Future<void> resendSignupCode(String email) => _repo.resendSignupCode(email);

  Future<void> sendPasswordResetCode(String email) =>
      _repo.sendPasswordResetCode(email);

  /// Step 2 of Şifremi unuttum. Holds the sign-in until [setNewPassword].
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    _recovering = true;
    try {
      await _repo.verifyRecoveryCode(email: email, code: code);
    } catch (_) {
      _recovering = false;
      rethrow;
    }
  }

  /// Step 3: sets the password, then signs in for real (→ Home). On error
  /// the hold stays, so the user can try another password.
  Future<void> setNewPassword(String password) async {
    final user = await _repo.updatePassword(password);
    _recovering = false;
    _setUser(user);
  }

  /// Leaving Şifremi unuttum after the code was verified: drops the
  /// half-finished session so nobody is signed in without a new password.
  Future<void> cancelRecovery() async {
    if (!_recovering) return;
    _recovering = false;
    try {
      await _repo.signOut();
    } on AuthFailure {
      // Offline: the stored session stays and signs in on the next start,
      // which is acceptable (the code proved the email belongs to them).
    }
  }

  /// Starts a new session for the same user, so every data provider (they
  /// watch userSessionProvider) loads again, like after a new sign-in. Used
  /// after a data reset in Profil.
  void reloadData() {
    final user = state;
    if (user != null) state = _newSession(user);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AppUser?>(AuthNotifier.new);

/// The current sign-in session: which user and which sign-in this is (null
/// when signed out).
///
/// Every data Notifier watches this in build(), so its state resets on
/// sign-out, on signing in again, and when a different user signs in.
///
/// It includes the session id, not just the user id: providers recompute
/// lazily, so signing out and back in as the same user could otherwise look
/// like "no change" and skip the reset.
final userSessionProvider = Provider<(String, int)?>(
  (ref) => ref.watch(
    authProvider.select(
      (user) => user == null ? null : (user.id, user.sessionId),
    ),
  ),
);
