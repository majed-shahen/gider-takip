import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/brandfetch_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/merchant_domains.dart';

/// A known chain's official logo (Brandfetch) in a [size]×[size] tile, with
/// the same shape as [IconTile].
///
/// Shows [fallback] (the usual text badge / icon tile) instead when there is
/// no Client ID, the shop is unknown, the logo is still loading, or loading
/// failed (offline, 404). Logos live only in Flutter's in-memory image cache,
/// so each one downloads once per app run and is never stored on disk.
class MerchantLogo extends ConsumerWidget {
  const MerchantLogo({
    super.key,
    required this.merchant,
    required this.badge,
    required this.fallback,
    this.size = defaultSize,
  });

  final String? merchant;
  final String? badge;
  final Widget fallback;
  final double size;

  static const double defaultSize = 40;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientId = ref.watch(brandfetchClientIdProvider);
    final domain = merchantDomain(merchant, badge);
    if (clientId == null || domain == null) return fallback;

    // Twice the tile size in pixels keeps the logo sharp on phone screens.
    final px = (size * 2).round();
    final radius = BorderRadius.circular(AppSpacing.iconTileRadius);
    return Image.network(
      brandfetchLogoUrl(domain, clientId, px: px),
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheWidth: px,
      cacheHeight: px,
      semanticLabel: merchant ?? badge,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (frame == null) return fallback;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: radius,
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(borderRadius: radius, child: child),
        );
      },
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
