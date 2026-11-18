/// The user's row in public.profiles (only the fields the app uses so far).
class Profile {
  const Profile({required this.displayName, required this.monthlyIncomeKurus});

  final String displayName;

  /// In kuruş.
  final int monthlyIncomeKurus;

  Profile copyWith({String? displayName, int? monthlyIncomeKurus}) => Profile(
    displayName: displayName ?? this.displayName,
    monthlyIncomeKurus: monthlyIncomeKurus ?? this.monthlyIncomeKurus,
  );
}
