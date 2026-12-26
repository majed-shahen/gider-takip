import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bills/providers/bills_providers.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/group.dart';
import '../data/groups_repository.dart';
import '../providers/groups_providers.dart';
import 'widgets/invite_code_card.dart';
import 'widgets/ledger_format.dart';
import 'widgets/member_avatars.dart';
import '../../../core/l10n/l10n.dart';

/// Grup detayı — docs/design/screens/GroupDetail.dc.html
///
/// Shows the group from [myGroupsProvider], so it updates with every reload
/// (after "Ödendi", leaving, removing a member).
class GroupDetailScreen extends ConsumerWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  // Gap between the blocks in the mockup.
  static const double _gap = 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsState = ref.watch(myGroupsProvider);
    final me = ref.watch(authProvider)?.id ?? '';

    GroupDetails? details;
    for (final g in groupsState.value ?? const <GroupDetails>[]) {
      if (g.group.id == groupId) details = g;
    }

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
            _Header(details: details),
            const SizedBox(height: _gap),
            AsyncStateView(
              values: [groupsState],
              onRetry: () => ref.invalidate(myGroupsProvider),
              builder: (context) => details == null
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: EmptyState(
                        icon: Icons.group_off_outlined,
                        title: context.l10n.groupNotFound,
                        message: context.l10n.groupNotMemberYou,
                      ),
                    )
                  : _GroupBody(details: details, me: me),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.details});

  final GroupDetails? details;

  @override
  Widget build(BuildContext context) {
    final details = this.details;
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: context.l10n.commonBack,
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.groups),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            details?.group.name ?? '',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        if (details != null)
          AppIconButton(
            icon: Icons.person_add_alt_outlined,
            semanticLabel: context.l10n.groupInvite,
            onTap: () => _showInvite(context, details.group),
          )
        else
          const SizedBox.square(dimension: AppSpacing.minTouch),
      ],
    );
  }

  static Future<void> _showInvite(BuildContext context, Group group) =>
      showAppBottomSheet<void>(
        context: context,
        builder: (sheetContext) => Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            0,
            AppSpacing.screenPaddingH,
            AppSpacing.sectionGap,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                sheetContext.l10n.groupInvite,
                style: AppTextStyles.sectionTitle,
              ),
              const SizedBox(height: 4),
              Text(
                sheetContext.l10n.groupInviteInfo,
                style: AppTextStyles.small,
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              InviteCodeCard(group: group),
            ],
          ),
        ),
      );
}

class _GroupBody extends ConsumerWidget {
  const _GroupBody({required this.details, required this.me});

  final GroupDetails details;
  final String me;

  static const double _gap = GroupDetailScreen._gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = details.currentMembers;
    final isOwner = current.any((m) => m.userId == me && m.isOwner);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroCard(
          details: details,
          myNet: details.netOf(me),
          myShare: details.monthOwedKurus[me] ?? 0,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () =>
              context.push(AppRoutes.addSharedExpensePath(details.group.id)),
          icon: const Icon(Icons.add),
          label: Text(context.l10n.groupAddSharedExpense),
        ),
        const SizedBox(height: _gap),
        _label(context.l10n.groupSettlement),
        const SizedBox(height: _gap),
        _BalancesCard(details: details, me: me),
        const SizedBox(height: _gap),
        _label(context.l10n.groupWhoPaidWhat),
        const SizedBox(height: _gap),
        _PaidBarsCard(details: details),
        const SizedBox(height: _gap),
        _label(context.l10n.groupMembers),
        const SizedBox(height: _gap),
        _MembersCard(details: details, me: me, isOwner: isOwner),
        const SizedBox(height: _gap),
        TextButton(
          onPressed: () => _leave(context, ref),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(context.l10n.groupLeave),
        ),
      ],
    );
  }

  Widget _label(String text) => Text(
    text,
    style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
  );

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    if (details.netOf(me) != 0) {
      _showMessage(messenger, settleBeforeLeavingMessage);
      return;
    }

    final others = [
      for (final m in details.currentMembers)
        if (m.userId != me) m,
    ];
    final iAmOwner = details.currentMembers.any(
      (m) => m.userId == me && m.isOwner,
    );
    final consequence = others.isEmpty
        ? currentL10n.groupLeaveLastMember
        : iAmOwner
        ? currentL10n.groupLeaveOwnerPasses(others.first.displayName)
        : currentL10n.groupLeaveNeedCode;

    final confirmed = await showConfirmDialog(
      context,
      title: context.l10n.groupLeaveQuestion(details.group.name),
      message: consequence,
      action: context.l10n.groupLeaveAction,
      danger: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(myGroupsProvider.notifier).leave(details.group.id);
    } catch (error) {
      _showMessage(messenger, groupErrorMessage(error));
      return;
    }
    // The group's expenses (my shares in them), bills and recurring items aren't
    // visible any more.
    ref.invalidate(expensesProvider);
    ref.invalidate(billsProvider);
    ref.invalidate(recurringExpensesProvider);
    _showMessage(messenger, currentL10n.groupLeft(details.group.name));
    if (context.mounted) context.go(AppRoutes.groups);
  }
}

/// "Toplamda sana borçlular ₺415,00", this month's spending and my share
/// of it.
class _HeroCard extends ConsumerWidget {
  const _HeroCard({
    required this.details,
    required this.myNet,
    required this.myShare,
  });

  final GroupDetails details;
  final int myNet;

  /// My shares of this month's group expenses. Shown instead of the
  /// mockup's "kişi başı" (total / members), which is wrong once shares
  /// aren't equal (task 38, "Kişi…").
  final int myShare;

  static const double _padding = 18;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = switch (myNet) {
      > 0 => context.l10n.groupTotalOwedToYou,
      < 0 => context.l10n.groupTotalYouOwe,
      _ => context.l10n.groupAllSquare,
    };
    final total = details.monthTotalKurus;
    final month = monthName(ref.watch(currentMonthProvider));
    final faded = AppTextStyles.labelRegular.copyWith(
      color: AppColors.surface.withValues(alpha: 0.85),
    );

    return Container(
      padding: const EdgeInsets.all(_padding),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.heroCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: faded),
          const SizedBox(height: 6),
          Text(
            formatKurus(myNet.abs()),
            style: AppTextStyles.amountLarge.copyWith(color: AppColors.surface),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.groupMonthShared(
              month,
              formatKurusCompact(total),
              formatKurus(myShare),
            ),
            style: faded,
          ),
        ],
      ),
    );
  }
}

/// "Hesaplaşma" (task 42): every other member with the balance between us,
/// person to person (no simplification): green "sana +₺X" (they owe me),
/// red "senden −₺X" (I owe them), or "Hesap kapandı". A member who left is
/// listed only while something is open. Tap: their Hesap defteri.
class _BalancesCard extends ConsumerWidget {
  const _BalancesCard({required this.details, required this.me});

  final GroupDetails details;
  final String me;

  static const double _avatarSize = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balancesState = ref.watch(pairBalancesProvider(details.group.id));
    final balances = balancesState.value;
    final others = [
      for (final m in details.members)
        if (m.userId != me && (m.isCurrent || (balances?[m.userId] ?? 0) != 0))
          m,
    ];
    if (others.isEmpty) {
      return _Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            context.l10n.groupNoOtherMembers,
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    return _Card(
      child: Column(
        children: [
          for (final (i, m) in others.indexed)
            _row(
              context,
              m,
              balances?[m.userId],
              showDivider: i < others.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    GroupMember member,
    int? balance, {
    required bool showDivider,
  }) {
    final settled = balance == 0;
    final name = _memberName(details, member.userId);
    return InkWell(
      onTap: () =>
          context.push(AppRoutes.ledgerPath(details.group.id, member.userId)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: showDivider
            ? const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              )
            : null,
        child: Row(
          children: [
            MemberAvatar(
              name: member.displayName,
              color: _colorOf(details, member.userId),
              size: _avatarSize,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w700,
                  color: settled ? AppColors.primary : null,
                ),
              ),
            ),
            if (balance != null)
              Text(
                pairBalanceText(balance),
                style: AppTextStyles.control.copyWith(
                  fontWeight: settled ? FontWeight.w400 : FontWeight.w700,
                  color: pairBalanceColor(balance),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "Kim ne kadar ödedi?": this month's paid amount per current member.
class _PaidBarsCard extends StatelessWidget {
  const _PaidBarsCard({required this.details});

  final GroupDetails details;

  static const double _barHeight = 8;

  @override
  Widget build(BuildContext context) {
    final members = details.currentMembers;
    final paid = [
      for (final m in members) details.monthPaidKurus[m.userId] ?? 0,
    ];
    final max = paid.fold(0, (a, b) => a > b ? a : b);
    final radius = BorderRadius.circular(_barHeight / 2);

    return _Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (final (i, m) in members.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    m.displayName,
                    style: AppTextStyles.control.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  formatKurusCompact(paid[i]),
                  style: AppTextStyles.control.copyWith(
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: radius,
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : paid[i] / max,
                minHeight: _barHeight,
                backgroundColor: AppColors.divider,
                color: memberColor(i),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The current members; the owner can remove the others.
class _MembersCard extends ConsumerWidget {
  const _MembersCard({
    required this.details,
    required this.me,
    required this.isOwner,
  });

  final GroupDetails details;
  final String me;
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = details.currentMembers;
    return _Card(
      child: Column(
        children: [
          for (final (i, m) in members.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: i < members.length - 1
                  ? const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.divider),
                      ),
                    )
                  : null,
              child: Row(
                children: [
                  MemberAvatar(name: m.displayName, color: memberColor(i)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.userId == me
                              ? context.l10n.memberYou(m.displayName)
                              : m.displayName,
                          style: AppTextStyles.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // Task 38: shares need not be equal any more.
                        Text(
                          context.l10n.groupMemberMonthShare(
                            formatKurus(details.monthOwedKurus[m.userId] ?? 0),
                          ),
                          style: AppTextStyles.small,
                        ),
                      ],
                    ),
                  ),
                  if (m.isOwner)
                    Text(
                      context.l10n.groupOwner,
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (isOwner && m.userId != me)
                    IconButton(
                      tooltip: context.l10n.groupRemoveMember(m.displayName),
                      icon: const Icon(
                        Icons.person_remove_outlined,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => _remove(context, ref, m),
                    )
                  else
                    // Keeps the rows the same height.
                    const SizedBox(height: AppSpacing.minTouch),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    GroupMember member,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: context.l10n.groupRemoveQuestion(member.displayName),
      message: context.l10n.groupRemoveInfo,
      action: context.l10n.groupRemoveAction,
      danger: true,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(myGroupsProvider.notifier)
          .removeMember(details.group.id, member.userId);
      _showMessage(messenger, currentL10n.groupRemoved(member.displayName));
    } catch (error) {
      _showMessage(messenger, groupErrorMessage(error));
    }
  }
}

/// White bordered card of the mockup (radius 18, side padding 14).
class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// A member's name; "Ahmet (ayrıldı)" for someone who left, "Ayrılan üye"
/// when the name isn't known (before migration 0011 returns former members).
String _memberName(GroupDetails details, String userId) {
  for (final m in details.members) {
    if (m.userId == userId) {
      return m.isCurrent
          ? m.displayName
          : currentL10n.memberLeft(m.displayName);
    }
  }
  return currentL10n.memberFormer;
}

/// The same color as on the member's avatar elsewhere (by position among the
/// current members); grey for someone who left.
Color _colorOf(GroupDetails details, String userId) {
  final i = details.currentMembers.indexWhere((m) => m.userId == userId);
  return i < 0 ? AppColors.textSecondary : memberColor(i);
}

void _showMessage(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
