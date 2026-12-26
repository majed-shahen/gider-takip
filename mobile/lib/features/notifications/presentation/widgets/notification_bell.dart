import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../providers/notification_center_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// The bell on Ana Sayfa (task 45): a red count of the unread notifications;
/// opens Bildirimler.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider);
    return Badge(
      isLabelVisible: unread > 0,
      label: Text('$unread'),
      backgroundColor: AppColors.danger,
      child: AppIconButton(
        icon: Icons.notifications_none,
        semanticLabel: context.l10n.notifTitle,
        onTap: () => context.push(AppRoutes.notifications),
      ),
    );
  }
}
