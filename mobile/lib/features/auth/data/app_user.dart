/// The signed-in account. The name and income live in the profile
/// (public.profiles), see profileProvider.
class AppUser {
  const AppUser({required this.id, required this.email, this.sessionId = 0});

  /// Supabase user id (auth.users.id), also the profiles row id.
  final String id;
  final String email;

  /// Different for every sign-in, so signing out and back in as the same
  /// user still counts as a new session (see userSessionProvider).
  final int sessionId;

  AppUser withSession(int sessionId) =>
      AppUser(id: id, email: email, sessionId: sessionId);
}
