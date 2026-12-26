import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../l10n/l10n.dart';

/// Bottom navigation bar from docs/design/screens/Home.dc.html:
/// four tabs plus a raised "Gider ekle" button in the middle.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.navigationShell,
    this.groupsBadge = 0,
  });

  final StatefulNavigationShell navigationShell;

  /// Task 44b: how many entries wait for my approval (red badge on Ortak
  /// Ev); 0 hides it.
  final int groupsBadge;

  static const double _barHeight = 84;
  static const double _bottomPadding = 14;

  void _onTabTap(int index) {
    // Tapping the active tab again returns to that tab's first page.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final current = navigationShell.currentIndex;

    return Container(
      height: _barHeight + bottomInset,
      padding: EdgeInsets.fromLTRB(8, 0, 8, _bottomPadding + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavTab(
            icon: Icons.home_outlined,
            label: context.l10n.navHome,
            selected: current == 0,
            onTap: () => _onTabTap(0),
          ),
          _NavTab(
            icon: Icons.format_list_bulleted,
            label: context.l10n.navHistory,
            selected: current == 1,
            onTap: () => _onTabTap(1),
          ),
          _AddButton(onTap: () => context.push(AppRoutes.addExpense)),
          _NavTab(
            icon: Icons.group_outlined,
            label: context.l10n.navGroups,
            badge: groupsBadge,
            selected: current == 2,
            onTap: () => _onTabTap(2),
          ),
          _NavTab(
            icon: Icons.bar_chart,
            label: context.l10n.navReport,
            selected: current == 3,
            onTap: () => _onTabTap(3),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// A red count on the icon; 0 hides it.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      value: badge > 0 ? context.l10n.navPendingApprovals(badge) : null,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: 56,
            minHeight: AppSpacing.minTouch,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text('$badge'),
                backgroundColor: AppColors.danger,
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: AppTextStyles.caption.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  static const double _size = 56;
  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(_radius);

    // The mockup uses margin-top: -26px, which moves the button 13px above
    // the tabs' center line.
    return Transform.translate(
      offset: const Offset(0, -13),
      child: Tooltip(
        message: context.l10n.navAddExpense,
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: borderRadius,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                offset: const Offset(0, 6),
                blurRadius: 16,
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: borderRadius,
              child: const Icon(Icons.add, size: 26, color: AppColors.surface),
            ),
          ),
        ),
      ),
    );
  }
}
