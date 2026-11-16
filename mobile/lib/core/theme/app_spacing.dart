/// Shape and spacing values from docs/design/design-system.md.
abstract final class AppSpacing {
  static const double screenPaddingH = 20;
  static const double onboardingPaddingH = 28;
  static const double authPaddingH = 24;

  /// Space below the SafeArea. The mockups use 56 because their top padding
  /// includes the status bar; screens wrap their content in SafeArea instead,
  /// because the status bar height differs between phones.
  static const double screenPaddingTop = 16;

  /// Space under a bottom-pinned button (e.g. Kaydet).
  static const double screenPaddingBottom = 32;

  static const double sectionGap = 20;

  static const double cardRadius = 18;
  static const double cardRadiusLarge = 20;
  static const double heroCardRadius = 24;
  static const double buttonRadius = 16;
  static const double inputRadius = 14;
  static const double innerBoxRadius = 14;
  static const double segmentRadius = 11;
  static const double iconTileRadius = 12;
  static const double chipRadius = 999;

  static const double buttonHeight = 54;
  static const double toggleHeight = 52;
  static const double inputHeight = 48;
  static const double chipHeight = 40;
  static const double filterChipHeight = 36;
  static const double minTouch = 44;
}
