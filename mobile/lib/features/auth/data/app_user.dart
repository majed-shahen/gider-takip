class AppUser {
  const AppUser({
    required this.email,
    required this.displayName,
    this.sessionId = 0,
  });

  final String email;
  final String displayName;

  /// Different for every sign-in, so signing out and back in as the same
  /// user still counts as a new session (see userSessionProvider).
  final int sessionId;

  AppUser copyWith({required String displayName}) =>
      AppUser(email: email, displayName: displayName, sessionId: sessionId);
}
