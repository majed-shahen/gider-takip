import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../../core/l10n/l10n.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.monthLabel,
    required this.userName,
  });

  final String monthLabel;
  final String userName;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(monthLabel, style: AppTextStyles.labelRegular),
              const SizedBox(height: 2),
              Text(
                context.l10n.homeGreeting(userName),
                style: AppTextStyles.headline,
              ),
            ],
          ),
        ),
        const NotificationBell(),
        const SizedBox(width: 10),
        UserAvatar(
          name: userName,
          semanticLabel: context.l10n.homeProfile,
          onTap: () => context.push(AppRoutes.profile),
        ),
      ],
    );
  }
}
