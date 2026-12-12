import 'package:flutter/material.dart';

/// Color tokens from docs/design/design-system.md.
abstract final class AppColors {
  static const Color primary = Color(0xFF0E7A5F);
  static const Color primaryDark = Color(0xFF0A5C47);
  static const Color primarySoft = Color(0xFFE3F2EC);

  static const Color warning = Color(0xFFE8772E);
  static const Color warningText = Color(0xFFB85410);
  static const Color warningSoft = Color(0xFFFCEBDD);

  /// Text on a warningSoft banner (Bütçe limitleri mockup).
  static const Color warningTextStrong = Color(0xFF6B3410);

  static const Color danger = Color(0xFFC2362B);

  /// "Çıkış yap" outline and text (Profil mockup).
  static const Color dangerBorder = Color(0xFFE9B8B3);
  static const Color dangerText = Color(0xFFA12A20);

  /// Background of a "you owe" pill, e.g. "-₺120" (Groups mockup).
  static const Color dangerSoft = Color(0xFFFBE4E2);

  static const Color background = Color(0xFFF6F7F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE3E8E5);
  static const Color inputBorder = Color(0xFFD5DDD9);
  static const Color divider = Color(0xFFEEF1EF);

  static const Color textPrimary = Color(0xFF12201B);
  static const Color textSecondary = Color(0xFF5B6B65);

  /// Background of the 3-option tab bar on Gider Ekle.
  static const Color segmentTrack = Color(0xFFE8ECEA);

  /// Soft shadow under the selected segment (black at 8 %).
  static const Color segmentShadow = Color(0x14000000);

  // Fiş tara (camera) screen: a dark page (Scan.dc.html).
  static const Color scanBackground = Color(0xFF0F1714);

  /// The camera preview area behind the photo.
  static const Color scanSurface = Color(0xFF1B2621);

  /// Corner brackets and the scan line.
  static const Color scanAccent = Color(0xFF3DDC97);

  /// The hint under the preview.
  static const Color scanHint = Color(0xFFC9D3CF);

  /// Buttons on the dark page (white at 12 %).
  static const Color scanButton = Color(0x1FFFFFFF);

  /// Over the photo being read (black at 40 %).
  static const Color scanDim = Color(0x66000000);
}

/// Background / text color pair for an expense category.
class CategoryColor {
  const CategoryColor(this.background, this.text, {Color? chart})
    : chart = chart ?? text;

  final Color background;
  final Color text;

  /// Chart segments on Rapor (Report.dc.html). Usually [text]; Market and
  /// Yeme-İçme use the design's brighter tones, so Yeme-İçme's brown text
  /// isn't mistaken for Kira's.
  final Color chart;

  static const market = CategoryColor(
    Color(0xFFE3F2EC),
    Color(0xFF0A5C47),
    chart: AppColors.primary,
  );
  static const fatura = CategoryColor(Color(0xFFE4ECF7), Color(0xFF1F4F8A));
  static const kira = CategoryColor(Color(0xFFF3E8DA), Color(0xFF7A4A12));
  static const yemeIcme = CategoryColor(
    Color(0xFFFCEBDD),
    Color(0xFF9A4A12),
    chart: AppColors.warning,
  );

  /// Used for both "Ulaşım" and "Kişisel bakım".
  static const ulasim = CategoryColor(Color(0xFFECE7F6), Color(0xFF4B3A8A));
  static const temizlik = CategoryColor(Color(0xFFE2F1F4), Color(0xFF1D5C66));
  static const eglence = CategoryColor(Color(0xFFFBE7EF), Color(0xFF8A2E5C));

  /// Grey pair for "Diğer" and empty states.
  static const neutral = CategoryColor(
    AppColors.divider,
    AppColors.textSecondary,
  );
}
