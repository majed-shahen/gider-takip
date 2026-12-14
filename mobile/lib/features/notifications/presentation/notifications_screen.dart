import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../data/notification_center.dart';
import '../providers/notification_center_providers.dart';

/// Bildirimler (task 45): only informs, no actions here. A tap opens the
/// screen where the action is. Opening it marks everything read; the rows
/// that were new stay bold until the next visit.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// The last visit, from before this one marked everything read.
  late final DateTime? _seenBefore = ref.read(notificationsSeenAtProvider);

  @override
  void initState() {
    super.initState();
    markNotificationsSeen(ref);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(notificationsProvider);
    final now = ref.read(clockProvider)();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => refreshNotifications(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingTop,
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingBottom,
            ),
            children: [
              _buildHeader(context),
              const SizedBox(height: AppSpacing.sectionGap),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: EmptyState(
                    icon: Icons.notifications_none,
                    title: 'Yeni bildirim yok',
                    message:
                        'Onaylar, faturalar, bütçe ve banka harcamaları '
                        'burada görünür.',
                  ),
                )
              else
                for (final section in NotificationSection.values)
                  ..._buildSection(section, [
                    for (final n in list)
                      if (sectionOf(n.at, now) == section) n,
                  ], now),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSection(
    NotificationSection section,
    List<AppNotification> items,
    DateTime now,
  ) {
    if (items.isEmpty) return const [];
    return [
      SectionHeader(title: section.title),
      const SizedBox(height: 8),
      for (final n in items)
        _NotificationRow(
          key: ValueKey(n.key),
          n: n,
          unread: n.isUnread(_seenBefore),
          time: relativeTime(n.at, now),
        ),
      const SizedBox(height: AppSpacing.sectionGap),
    ];
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: 'Geri',
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            'Bildirimler',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        const SizedBox(width: AppSpacing.minTouch),
      ],
    );
  }
}

const _unreadColors = CategoryColor(
  AppColors.primarySoft,
  AppColors.primaryDark,
);

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    super.key,
    required this.n,
    required this.unread,
    required this.time,
  });

  final AppNotification n;
  final bool unread;
  final String time;

  @override
  Widget build(BuildContext context) {
    final amount = n.amountText;
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
      // Ortak Ev is a tab: go there (pushing a tab page over this one
      // would stack a second bottom bar).
      onTap: () => n.route.startsWith(AppRoutes.groups)
          ? context.go(n.route)
          : context.push(n.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile.icon(
              n.icon,
              colors: unread ? _unreadColors : CategoryColor.neutral,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.text,
                    style: unread ? AppTextStyles.bodyBold : AppTextStyles.body,
                  ),
                  const SizedBox(height: 2),
                  Text(time, style: AppTextStyles.small),
                ],
              ),
            ),
            if (amount != null) ...[
              const SizedBox(width: 8),
              Text(
                amount,
                style: unread ? AppTextStyles.bodyBold : AppTextStyles.body,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
