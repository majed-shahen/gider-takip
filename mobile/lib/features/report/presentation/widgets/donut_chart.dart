import 'dart:math';

import 'package:flutter/material.dart';

/// One donut segment: its value (kuruş) and color.
typedef DonutSegment = ({int value, Color color});

/// A ring of [segments], clockwise from the top, with small gaps between
/// them. Display only (values become angles here; money stays int).
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.semanticLabel,
    this.size = 116,
    this.thickness = 18,
  });

  final List<DonutSegment> segments;
  final String semanticLabel;
  final double size;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _DonutPainter(segments, thickness)),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.thickness);

  final List<DonutSegment> segments;
  final double thickness;

  /// Gap between segments, in radians (like the design's 2px gaps).
  static const double _gap = 0.04;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold(0, (sum, s) => sum + s.value);
    if (total <= 0) return;
    final rect = Rect.fromLTWH(
      thickness / 2,
      thickness / 2,
      size.width - thickness,
      size.height - thickness,
    );
    final gap = segments.length > 1 ? _gap : 0.0;
    var start = -pi / 2;
    for (final s in segments) {
      final sweep = 2 * pi * s.value / total;
      if (sweep > gap) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          sweep - gap,
          false,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = thickness,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.segments != segments || old.thickness != thickness;
}
