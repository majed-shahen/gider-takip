import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/text_utils.dart';
import '../data/app_user.dart';

/// The signed-in user, or null when signed out.
///
/// Fake for now: every sign-in succeeds. When Supabase is added only the
/// bodies of these methods change; screens keep calling them the same way.
class AuthNotifier extends Notifier<AppUser?> {
  static const _fakeDelay = Duration(milliseconds: 400);

  /// Counts sign-ins; each one gets a new AppUser.sessionId.
  int _sessions = 0;

  @override
  AppUser? build() => null;

  Future<void> signIn({required String email, required String password}) async {
    await Future<void>.delayed(_fakeDelay);
    state = AppUser(
      email: email,
      displayName: _nameFromEmail(email),
      sessionId: ++_sessions,
    );
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(_fakeDelay);
    state = AppUser(email: email, displayName: name, sessionId: ++_sessions);
  }

  /// Changes only the shown name. Data providers watch [userSessionProvider]
  /// (not the whole user), so this does not reset them.
  void updateDisplayName(String name) {
    final user = state;
    if (user == null) return;
    state = user.copyWith(displayName: name.trim());
  }

  void signOut() => state = null;

  /// "majed.shahen@mail.com" → "Majed"
  static String _nameFromEmail(String email) {
    final first = email.split('@').first.split(RegExp(r'[._\-+]')).first;
    if (first.isEmpty) return email;
    return trUpper(first[0]) + first.substring(1);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AppUser?>(AuthNotifier.new);

/// The current sign-in session: who is signed in and which sign-in this is
/// (null when signed out). The email serves as the user id until Supabase
/// provides a real one.
///
/// Every data Notifier watches this in build(), so its state resets on
/// sign-out, on signing in again, and when a different user signs in —
/// wherever that happens. Editing the display name keeps the same session.
///
/// It includes the session id, not just the email: providers recompute
/// lazily, so signing out and back in as the same user could otherwise look
/// like "no change" (email → email) and skip the reset.
final userSessionProvider = Provider<(String, int)?>(
  (ref) => ref.watch(
    authProvider.select(
      (user) => user == null ? null : (user.email, user.sessionId),
    ),
  ),
);
