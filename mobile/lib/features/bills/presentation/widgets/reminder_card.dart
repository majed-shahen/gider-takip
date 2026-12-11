import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../providers/bills_providers.dart';

/// The in-app "Son ödeme günü hatırlat" reminder: one line per recurring
/// item due tomorrow that I pay (recurringRemindersProvider). Nothing when
/// there is none, so screens can always include it.
class ReminderCard extends ConsumerWidget {
  const ReminderCard({super.key, this.bottomGap = 0});

  /// Space below the card, only when it is shown.
  final double bottomGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(recurringRemindersProvider);
    if (reminders.isEmpty) return const SizedBox.shrink();

    final style = AppTextStyles.control.copyWith(
      color: AppColors.warningTextStrong,
      fontWeight: FontWeight.w400,
      height: 1.45,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warningSoft,
          borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              color: AppColors.warning,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final text in reminders) Text(text, style: style),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
