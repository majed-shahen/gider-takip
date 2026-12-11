import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// The green corner brackets and scan line drawn over the camera preview
/// (Scan.dc.html). While [reading], the line moves up and down.
class ScanFrame extends StatefulWidget {
  const ScanFrame({super.key, required this.reading});

  final bool reading;

  @override
  State<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<ScanFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ScanFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reading != widget.reading) _sync();
  }

  void _sync() {
    if (widget.reading) {
      _line.repeat(reverse: true);
    } else {
      _line.stop();
      _line.value = _restingLine;
    }
  }

  /// The mockup's line sits at 46 % of the height; as an animation value
  /// between the top (0) and bottom (1) brackets.
  static const double _restingLine = 0.46;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _line,
        builder: (context, _) => CustomPaint(
          painter: _FramePainter(_line.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.linePosition);

  /// 0 = top bracket, 1 = bottom bracket.
  final double linePosition;

  // Sizes from the mockup (a 350 px wide preview).
  static const double _insetX = 50;
  static const double _insetY = 40;
  static const double _arm = 36;
  static const double _stroke = 4;
  static const double _radius = 10;
  static const double _lineInsetX = 60;
  static const double _lineHeight = 2;
  static const double _glow = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final bracket = Paint()
      ..color = AppColors.scanAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.butt;

    final left = _insetX + _stroke / 2;
    final right = size.width - _insetX - _stroke / 2;
    final top = _insetY + _stroke / 2;
    final bottom = size.height - _insetY - _stroke / 2;

    // Each corner: an arm along x, a rounded corner, an arm along y.
    void corner(double x, double y, double dx, double dy) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * _arm)
          ..lineTo(x, y + dy * _radius)
          ..quadraticBezierTo(x, y, x + dx * _radius, y)
          ..lineTo(x + dx * _arm, y),
        bracket,
      );
    }

    corner(left, top, 1, 1);
    corner(right, top, -1, 1);
    corner(left, bottom, 1, -1);
    corner(right, bottom, -1, -1);

    final lineY = top + (bottom - top) * linePosition;
    final line = Rect.fromLTWH(
      _lineInsetX,
      lineY - _lineHeight / 2,
      size.width - 2 * _lineInsetX,
      _lineHeight,
    );
    canvas.drawRect(
      line,
      Paint()
        ..color = AppColors.scanAccent
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _glow / 2),
    );
    canvas.drawRect(line, Paint()..color = AppColors.scanAccent);
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) =>
      oldDelegate.linePosition != linePosition;
}
