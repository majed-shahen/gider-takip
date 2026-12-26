import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/group.dart';
import '../providers/groups_providers.dart';
import 'widgets/approvals_section.dart';
import 'widgets/create_group_sheet.dart';
import 'widgets/group_card.dart';
import 'widgets/join_group_sheet.dart';
import '../../../core/l10n/l10n.dart';

/// Ortak Ev — docs/design/screens/Groups.dc.html
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key, this.highlightApproval});

  /// `expense:<id>` / `ledger:<id>`: the approval card to scroll to and
  /// highlight (a tap in Bildirimler, task 45).
  final String? highlightApproval;

  // Gap between the blocks in the mockup.
  static const double _gap = 18;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsState = ref.watch(myGroupsProvider);
    final userId = ref.watch(authProvider)?.id ?? '';

    return Scaffold(
      // bottom: false — the bottom nav bar already handles the bottom inset.
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(myGroupsProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingTop,
              AppSpacing.screenPaddingH,
              AppSpacing.sectionGap,
            ),
            children: [
              Text(
                context.l10n.commonSharedHouse,
                style: AppTextStyles.screenTitle,
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.groupsSubtitle,
                style: AppTextStyles.control.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: _gap),
              AsyncStateView(
                values: [groupsState],
                onRetry: () => ref.invalidate(myGroupsProvider),
                builder: (context) => _buildContent(
                  context,
                  groups: groupsState.requireValue,
                  userId: userId,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<GroupDetails> groups,
    required String userId,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (groups.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: EmptyState(
              icon: Icons.group_outlined,
              title: context.l10n.groupsEmptyTitle,
              message: context.l10n.groupsEmptyMessage,
            ),
          )
        else ...[
          // Task 44b: what waits for my answer, at the very top.
          ApprovalsSection(groups: groups, highlightKey: highlightApproval),
          _TotalsCard(totals: totalBalances(groups, userId)),
          const SizedBox(height: _gap),
          Text(
            context.l10n.groupsYours,
            style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
          ),
          for (final (i, details) in groups.indexed) ...[
            const SizedBox(height: _gap),
            GroupCard(
              details: details,
              myNetKurus: details.netOf(userId),
              index: i,
              onTap: () =>
                  context.push(AppRoutes.groupDetailPath(details.group.id)),
            ),
          ],
        ],
        const SizedBox(height: _gap),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => showCreateGroupSheet(context),
                child: Text(context.l10n.groupCreate),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _join(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary, width: 1.5),
                ),
                child: Text(context.l10n.groupJoinWithCode),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _join(BuildContext context) async {
    final result = await showJoinGroupSheet(context);
    if (result == null || !context.mounted) return;
    final (group, outcome) = result;
    final message = switch (outcome) {
      JoinResult.joined => context.l10n.groupJoined(group.name),
      JoinResult.alreadyMember => context.l10n.groupAlreadyIn(group.name),
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    // Open the group, like tapping its card.
    context.push(AppRoutes.groupDetailPath(group.id));
  }
}

/// "Sana borçlu ₺415" / "Senin borcun ₺120", over all my groups.
class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals});

  final ({int owedToMe, int iOwe}) totals;

  @override
  Widget build(BuildContext context) {
    Widget column(String label, int kurus, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
          ),
          Text(
            formatKurusCompact(kurus),
            style: AppTextStyles.headline.copyWith(color: color),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          column(context.l10n.groupOwesYou, totals.owedToMe, AppColors.primary),
          const SizedBox(width: 12),
          column(context.l10n.groupYouOwe, totals.iOwe, AppColors.danger),
        ],
      ),
    );
  }
}
