import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/text_utils.dart';
import '../data/app_user.dart';

/// The signed-in user, or null when signed out.
///
/// Fake for now: every sign-in succeeds. When Supabase is added only the
/// bodies of these methods change; screens keep calling them the same way.
class AuthNotifier extends Notifier<AppUser?> {
  static const _fakeDelay = Duration(milliseconds: 400);

  @override
  AppUser? build() => null;

  Future<void> signIn({required String email, required String password}) async {
    await Future<void>.delayed(_fakeDelay);
    state = AppUser(email: email, displayName: _nameFromEmail(email));
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(_fakeDelay);
    state = AppUser(email: email, displayName: name);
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
