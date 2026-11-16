import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// The three split receipts from docs/design/screens/SplashB.dc.html,
/// drawn in Flutter so each receipt can be animated on its own.
///
/// [progress] 0 → 1 moves the side receipts out from behind the middle one
/// (it may overshoot slightly above 1 with a "back" curve).
class SplitReceipts extends StatelessWidget {
  const SplitReceipts({super.key, required this.progress});

  final double progress;

  // Sizes from the SVG (viewBox 300×230, each receipt 90×170).
  static const double width = 300;
  static const double height = 230;
  static const double _receiptWidth = 90;
  static const double _receiptHeight = 170;
  static const double _top = 30;
  static const double _middleLeft = 105;
  static const double _middleLift = 14;
  static const double _sideAngle = 8 * pi / 180;
  static const double _sideOpacity = 0.9;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Sides first, so they start hidden behind the middle receipt.
          _side(finalLeft: 14, angle: -_sideAngle, origin: const Offset(1, 5)),
          _side(finalLeft: 196, angle: _sideAngle, origin: const Offset(-1, 5)),
          const Positioned(
            left: _middleLeft,
            top: _top - _middleLift,
            width: _receiptWidth,
            height: _receiptHeight,
            child: _Receipt(badge: _Badge.pie),
          ),
        ],
      ),
    );
  }

  /// A side receipt at [finalLeft], rotated by [angle] around the SVG's
  /// rotation point ([origin] is that point relative to the receipt center).
  Widget _side({
    required double finalLeft,
    required double angle,
    required Offset origin,
  }) {
    final t = progress;
    return Positioned(
      left: _middleLeft + (finalLeft - _middleLeft) * t,
      top: _top - _middleLift * (1 - t),
      width: _receiptWidth,
      height: _receiptHeight,
      child: Opacity(
        opacity: (_sideOpacity * t).clamp(0.0, _sideOpacity),
        child: Transform.rotate(
          angle: angle * t,
          origin: origin,
          child: const _Receipt(badge: _Badge.avatar),
        ),
      ),
    );
  }
}

enum _Badge { avatar, pie }

class _Receipt extends StatelessWidget {
  const _Receipt({required this.badge});

  final _Badge badge;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ReceiptPainter(badge));
}

/// One receipt in a 90×170 box: white body with a torn bottom, three line
/// bars, and a badge (a person, or the orange "your share" pie).
class _ReceiptPainter extends CustomPainter {
  const _ReceiptPainter(this.badge);

  final _Badge badge;

  static const _badgeCenter = Offset(45, 130);

  @override
  void paint(Canvas canvas, Size size) {
    // Scale the 90×170 SVG coordinates to the given size.
    canvas.scale(size.width / 90, size.height / 170);

    final body = Path()
      ..moveTo(0, 0)
      ..lineTo(90, 0)
      ..lineTo(90, 170);
    // Torn bottom edge: zigzag back to the left.
    const zigzag = [79, 68, 57, 46, 35, 24, 13, 0];
    for (final (i, x) in zigzag.indexed) {
      body.lineTo(x.toDouble(), i.isEven ? 162 : 170);
    }
    body.close();
    canvas.drawPath(body, Paint()..color = AppColors.surface);

    final bar = Paint()..color = AppColors.primary.withValues(alpha: 0.3);
    for (final (y, w) in const [(24.0, 54.0), (46.0, 40.0), (68.0, 48.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(14, y, w, 9),
          const Radius.circular(4.5),
        ),
        bar,
      );
    }

    switch (badge) {
      case _Badge.avatar:
        canvas.drawCircle(
          _badgeCenter,
          15,
          Paint()..color = AppColors.primarySoft,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: _badgeCenter, width: 14, height: 10),
            const Radius.circular(5),
          ),
          Paint()..color = AppColors.primaryDark,
        );
      case _Badge.pie:
        canvas.drawCircle(_badgeCenter, 17, Paint()..color = AppColors.warning);
        // White quarter, top-right: "your share".
        canvas.drawArc(
          Rect.fromCircle(center: _badgeCenter, radius: 17),
          -pi / 2,
          pi / 2,
          true,
          Paint()..color = AppColors.surface,
        );
    }
  }

  @override
  bool shouldRepaint(_ReceiptPainter old) => old.badge != badge;
}
