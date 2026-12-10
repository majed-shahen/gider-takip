import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'icon_tile.dart';

/// "Nothing here yet": a grey icon tile, a title and a short hint, centered.
/// Used by Home, History and Budget. Callers add the space around it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconTile.icon(icon, colors: CategoryColor.neutral),
        const SizedBox(height: 12),
        Text(
          title,
          style: AppTextStyles.sectionTitleSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(message, style: AppTextStyles.small, textAlign: TextAlign.center),
      ],
    );
  }
}
