import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

/// The white bordered card of Report.dc.html (radius 20, padding 16).
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.child,
    this.radius = AppSpacing.cardRadiusLarge,
    this.padding = 16,
  });

  final Widget child;
  final double radius;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}
