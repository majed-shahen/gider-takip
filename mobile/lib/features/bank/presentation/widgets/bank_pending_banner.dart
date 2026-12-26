import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../providers/bank_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// Home: "2 banka harcaması onay bekliyor ›", only when there are some.
/// (Not in Home.dc.html: the only way to notice new ones on Home.)
class BankPendingBanner extends ConsumerWidget {
  const BankPendingBanner({super.key, this.bottomGap = 0});

  /// Space below the banner, only when it is shown.
  final double bottomGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingBankCountProvider);
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Material(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.bankAlert),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.sms_outlined, color: AppColors.primaryDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.l10n.bankPendingCount(count),
                    style: AppTextStyles.control.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.primaryDark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
