import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/l10n/l10n.dart';

/// The scanned photo, 44×44 in a review screen's header (Tarama Sonucu,
/// Faturayı kontrol et); tap to zoom.
class ScanPhotoThumbnail extends StatelessWidget {
  const ScanPhotoThumbnail({
    super.key,
    required this.photo,
    required this.onTap,
    this.label,
  });

  final Uint8List photo;
  final VoidCallback onTap;

  /// Tooltip and screen-reader label.
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label ?? context.l10n.receiptPhoto,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSpacing.minTouch,
            child: Image.memory(
              photo,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              semanticLabel: label ?? context.l10n.receiptPhoto,
              errorBuilder: (context, error, stack) => const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
