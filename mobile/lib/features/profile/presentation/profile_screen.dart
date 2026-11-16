import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/icon_tile.dart';

/// TEMPORARY Profil screen: only the "Bütçe limitleri" row, so Budget can be
/// reached the way the design does it (Home → avatar → Profil → Bütçe).
/// Replaced by the real Profile screen (docs/design/screens/Profile.dc.html)
/// in the next task.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingBottom,
          ),
          children: [
            Row(
              children: [
                AppIconButton(
                  icon: Icons.arrow_back,
                  semanticLabel: 'Geri',
                  onTap: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.home),
                ),
                Expanded(
                  child: Text(
                    'Profil',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.sectionTitle,
                  ),
                ),
                const SizedBox(width: AppSpacing.minTouch),
              ],
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const IconTile.icon(
                  Icons.pie_chart_outline,
                  colors: CategoryColor.market,
                ),
                title: Text('Bütçe limitleri', style: AppTextStyles.bodyStrong),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textSecondary,
                ),
                onTap: () => context.push(AppRoutes.budget),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
