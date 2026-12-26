import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/today_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/group.dart';
import 'member_avatars.dart';
import '../../../../core/l10n/l10n.dart';

/// Tile colors for the groups in the list, in turn (Groups mockup: brown
/// house, then purple).
const _tileColors = [
  CategoryColor.kira,
  CategoryColor.ulasim,
  CategoryColor.temizlik,
  CategoryColor.eglence,
];

/// One group on Ortak Ev: icon, name, "3 kişi · Kasım: ₺10.940", my
/// balance pill, and the members.
class GroupCard extends ConsumerWidget {
  const GroupCard({
    super.key,
    required this.details,
    required this.myNetKurus,
    required this.index,
    required this.onTap,
  });

  final GroupDetails details;
  final int myNetKurus;

  /// Position in the list (picks the tile color).
  final int index;
  final VoidCallback onTap;

  static const double _tileSize = 46;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = details.currentMembers;
    final month = monthName(ref.watch(currentMonthProvider));
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconTile.icon(
                    Icons.home_outlined,
                    colors: _tileColors[index % _tileColors.length],
                    size: _tileSize,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          details.group.name,
                          style: AppTextStyles.sectionTitleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          context.l10n.groupCardLine(
                            members.length,
                            month,
                            formatKurusCompact(details.monthTotalKurus),
                          ),
                          style: AppTextStyles.labelRegular.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  BalancePill(netKurus: myNetKurus),
                ],
              ),
              const SizedBox(height: 12),
              MemberAvatarRow(members: members),
            ],
          ),
        ),
      ),
    );
  }
}

/// My balance in a group: "+₺415" (green), "-₺120" (red) or "Denk".
class BalancePill extends StatelessWidget {
  const BalancePill({super.key, required this.netKurus});

  final int netKurus;

  @override
  Widget build(BuildContext context) {
    final (text, background, color) = switch (netKurus) {
      > 0 => (
        '+${formatKurusCompact(netKurus)}',
        AppColors.primarySoft,
        AppColors.primaryDark,
      ),
      < 0 => (
        formatKurusCompact(netKurus),
        AppColors.dangerSoft,
        AppColors.dangerText,
      ),
      _ => (
        context.l10n.groupSquare,
        AppColors.divider,
        AppColors.textSecondary,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
