import 'dart:math';

import 'package:flutter/widgets.dart';

/// Where everything on the splash sits, computed from the screen size, so the
/// first frame matches the native splash exactly and the final frame matches
/// docs/design/screens/SplashB.dc.html.
///
/// Native splash size: Android 12+ always draws the splash icon at 240×240 dp
/// (with an icon background color set). Older Android draws the 960 px
/// pre-12 image as xxxhdpi (4×), which is also 240 dp. Both are centered on
/// the full screen. Flutter logical pixels are dp, so the image is a 240×240
/// square at the screen center.
class SplashGeometry {
  SplashGeometry({required this.screenSize, required this.padding});

  final Size screenSize;

  /// Safe-area insets (status bar, navigation bar).
  final EdgeInsets padding;

  /// Size of the native splash icon on screen, in dp.
  static const double nativeIconSize = 240;

  /// splash_android12.png is 1152×1152 px.
  static const double imagePx = 1152;

  /// The receipt body (without the badge) inside that image, in px.
  /// Measured from the PNG.
  static const Rect bodyInImagePx = Rect.fromLTRB(404, 356, 664, 770);

  // SplashB layout values (dp).
  static const double sidePadding = 28;
  static const double receiptsWidth = 300;
  static const double receiptsHeight = 230;
  static const double gapAfterReceipts = 40;
  static const double wordmarkHeight = 44; // 44px font, line height 1
  static const double gapAfterWordmark = 8;
  static const double taglineHeight = 19.5; // 15px font, line height 1.3
  static const double dotsBottomGap = 48;
  static const double dotSize = 8;

  // Middle receipt inside the 300×230 receipts box (SVG units).
  static const double _middleLeft = 105;
  static const double _middleTop = 16; // 30 − 14 lift
  static const double _receiptWidth = 90;
  static const double _receiptHeight = 170;

  /// dp per image px on the first frame: 240 / 1152 ≈ 0.208.
  static double get nativeScale => nativeIconSize / imagePx;

  /// The native splash image on the first frame.
  Rect get nativeImageRect => Rect.fromCenter(
    center: screenSize.center(Offset.zero),
    width: nativeIconSize,
    height: nativeIconSize,
  );

  /// The receipt body on the first frame (where the move starts).
  Rect get nativeBodyRect {
    final image = nativeImageRect;
    final s = nativeScale;
    return Rect.fromLTRB(
      image.left + bodyInImagePx.left * s,
      image.top + bodyInImagePx.top * s,
      image.left + bodyInImagePx.right * s,
      image.top + bodyInImagePx.bottom * s,
    );
  }

  /// Receipts scale down on screens narrower than 300 + 2×28 dp.
  double get receiptsScale =>
      min(1.0, (screenSize.width - 2 * sidePadding) / receiptsWidth);

  /// Top of the dots row.
  double get dotsTop =>
      screenSize.height - padding.bottom - dotsBottomGap - dotSize;

  double get _groupHeight =>
      receiptsHeight * receiptsScale +
      gapAfterReceipts +
      wordmarkHeight +
      gapAfterWordmark +
      taglineHeight;

  /// The receipts + wordmark + tagline group is centered between the top
  /// safe inset and the dots row.
  double get _groupTop {
    final areaTop = padding.top;
    final areaHeight = dotsTop - areaTop;
    return areaTop + (areaHeight - _groupHeight) / 2;
  }

  Rect get receiptsBoxRect {
    final r = receiptsScale;
    return Rect.fromLTWH(
      (screenSize.width - receiptsWidth * r) / 2,
      _groupTop,
      receiptsWidth * r,
      receiptsHeight * r,
    );
  }

  /// The middle receipt in the final layout (where the move ends).
  Rect get finalBodyRect {
    final box = receiptsBoxRect;
    final r = receiptsScale;
    return Rect.fromLTWH(
      box.left + _middleLeft * r,
      box.top + _middleTop * r,
      _receiptWidth * r,
      _receiptHeight * r,
    );
  }

  double get wordmarkTop => receiptsBoxRect.bottom + gapAfterReceipts;

  double get taglineTop => wordmarkTop + wordmarkHeight + gapAfterWordmark;
}
