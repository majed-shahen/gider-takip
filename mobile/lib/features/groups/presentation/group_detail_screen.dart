import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bills/providers/bills_providers.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/group.dart';
import '../data/groups_repository.dart';
import '../data/settle_up.dart';
import '../providers/groups_providers.dart';
import 'widgets/invite_code_card.dart';
import 'widgets/member_avatars.dart';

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
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: EmptyState(
                        icon: Icons.group_off_outlined,
                        title: 'Grup bulunamadı',
                        message: 'Bu grubun üyesi değilsin.',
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
          semanticLabel: 'Geri',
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
            semanticLabel: 'Üye davet et',
            onTap: () => _showInvite(context, details.group),
          )
        else
          const SizedBox.square(dimension: AppSpacing.minTouch),
      ],
    );
  }

  static Future<void> _showInvite(
    BuildContext context,
    Group group,
  ) => showAppBottomSheet<void>(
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
          Text('Üye davet et', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(
            'Ev arkadaşların bu kodla "Kodla katıl" diyerek gruba girebilir.',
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
    final transfers = simplifyDebts({
      for (final b in details.balances) b.userId: b.netKurus,
    });
    final isOwner = current.any((m) => m.userId == me && m.isOwner);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroCard(details: details, myNet: details.netOf(me)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () =>
              context.push(AppRoutes.addSharedExpensePath(details.group.id)),
          icon: const Icon(Icons.add),
          label: const Text('Ortak gider ekle'),
        ),
        const SizedBox(height: _gap),
        _label('Hesaplaşma'),
        const SizedBox(height: _gap),
        _TransfersCard(details: details, transfers: transfers, me: me),
        const SizedBox(height: _gap),
        _label('Kim ne kadar ödedi?'),
        const SizedBox(height: _gap),
        _PaidBarsCard(details: details),
        const SizedBox(height: _gap),
        _label('Üyeler'),
        const SizedBox(height: _gap),
        _MembersCard(details: details, me: me, isOwner: isOwner),
        const SizedBox(height: _gap),
        TextButton(
          onPressed: () => _leave(context, ref),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Gruptan ayrıl'),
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
        ? 'Son üye sensin: grup kapanır ve kimse katılamaz.'
        : iAmOwner
        ? 'Grup yöneticiliği ${others.first.displayName} adlı üyeye geçer.'
        : 'Tekrar katılmak için davet kodu gerekir.';

    final confirmed = await _confirm(
      context,
      title: '${details.group.name} grubundan ayrılınsın mı?',
      message: consequence,
      action: 'Ayrıl',
      danger: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(myGroupsProvider.notifier).leave(details.group.id);
    } catch (error) {
      _showMessage(messenger, groupErrorMessage(error));
      return;
    }
    // The group's expenses (and my shares in them) and its bills aren't
    // visible any more.
    ref.invalidate(expensesProvider);
    ref.invalidate(billsProvider);
    _showMessage(messenger, '${details.group.name} grubundan ayrıldın.');
    if (context.mounted) context.go(AppRoutes.groups);
  }
}

/// "Toplamda sana borçlular ₺415,00" and this month's spending.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.details, required this.myNet});

  final GroupDetails details;
  final int myNet;

  static const double _padding = 18;

  @override
  Widget build(BuildContext context) {
    final title = switch (myNet) {
      > 0 => 'Toplamda sana borçlular',
      < 0 => 'Toplamda borcun',
      _ => 'Hesaplar denk',
    };
    final total = details.monthTotalKurus;
    final people = details.currentMembers.length;
    // Rounded to whole lira, like the mockup's "kişi başı ₺3.647".
    final perPerson = people == 0 ? 0 : _roundToLira(total, people);
    final month = trMonthName(DateTime.now());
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
            '$month ortak harcama: ${formatKurusCompact(total)}'
            ' · kişi başı ${formatKurus(perPerson, showDecimals: false)}',
            style: faded,
          ),
        ],
      ),
    );
  }

  /// [total] / [people], rounded to the nearest lira (in kuruş).
  static int _roundToLira(int total, int people) {
    final share = (total + people ~/ 2) ~/ people;
    return (share + 50) ~/ 100 * 100;
  }
}

/// "Ahmet → sana ₺275 [Ödendi]" rows.
class _TransfersCard extends ConsumerWidget {
  const _TransfersCard({
    required this.details,
    required this.transfers,
    required this.me,
  });

  final GroupDetails details;
  final List<Transfer> transfers;
  final String me;

  static const double _avatarSize = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (transfers.isEmpty) {
      return _Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Herkes denk, ödenecek borç yok.',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    return _Card(
      child: Column(
        children: [
          for (final (i, t) in transfers.indexed)
            _row(context, ref, t, showDivider: i < transfers.length - 1),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    Transfer t, {
    required bool showDivider,
  }) {
    final from = _memberName(details, t.fromUserId);
    final fromIsMe = t.fromUserId == me;
    final toIsMe = t.toUserId == me;
    final bold = AppTextStyles.control.copyWith(fontWeight: FontWeight.w700);
    // Only the receiver confirms a payment. The debtor may have left the
    // group: 0011 accepts a payment with a former member.
    final canConfirm = toIsMe && _isCurrent(details, me);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: Row(
        children: [
          MemberAvatar(
            name: fromIsMe ? _memberName(details, me) : from,
            color: _colorOf(details, t.fromUserId),
            size: _avatarSize,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: AppTextStyles.control.copyWith(
                  fontWeight: FontWeight.w400,
                ),
                children: [
                  TextSpan(text: fromIsMe ? 'Sen' : from, style: bold),
                  TextSpan(
                    text: toIsMe
                        ? ' → sana '
                        : ' → ${_memberName(details, t.toUserId)} ',
                  ),
                  TextSpan(
                    text: formatKurusCompact(t.amountKurus),
                    style: bold,
                  ),
                ],
              ),
            ),
          ),
          if (canConfirm)
            OutlinedButton(
              onPressed: () => _confirmPaid(context, ref, t, from),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, _avatarSize),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.segmentRadius),
                ),
                side: const BorderSide(color: AppColors.primary, width: 1.5),
                textStyle: AppTextStyles.label,
              ),
              child: const Text('Ödendi'),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmPaid(
    BuildContext context,
    WidgetRef ref,
    Transfer t,
    String from,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final amount = formatKurusCompact(t.amountKurus);
    final confirmed = await _confirm(
      context,
      title: '$from sana $amount ödedi mi?',
      message: 'Ödeme kaydedilir ve bakiyeler güncellenir.',
      action: 'Ödendi',
    );
    if (!confirmed) return;
    try {
      await ref
          .read(myGroupsProvider.notifier)
          .settle(
            groupId: details.group.id,
            fromUserId: t.fromUserId,
            amountKurus: t.amountKurus,
          );
      _showMessage(messenger, '$from ile hesaplaştınız: $amount');
    } catch (error) {
      _showMessage(messenger, groupErrorMessage(error));
    }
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
                    child: Text(
                      m.userId == me ? '${m.displayName} (sen)' : m.displayName,
                      style: AppTextStyles.bodyStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (m.isOwner)
                    Text(
                      'Kurucu',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (isOwner && m.userId != me)
                    IconButton(
                      tooltip: '${m.displayName} adlı üyeyi çıkar',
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
    final confirmed = await _confirm(
      context,
      title: '${member.displayName} gruptan çıkarılsın mı?',
      message: 'Bakiyesi grupta kalır ve hesaplaşmada görünmeye devam eder.',
      action: 'Çıkar',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(myGroupsProvider.notifier)
          .removeMember(details.group.id, member.userId);
      _showMessage(messenger, '${member.displayName} gruptan çıkarıldı.');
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
      return m.isCurrent ? m.displayName : '${m.displayName} (ayrıldı)';
    }
  }
  return 'Ayrılan üye';
}

bool _isCurrent(GroupDetails details, String userId) =>
    details.currentMembers.any((m) => m.userId == userId);

/// The same color as on the member's avatar elsewhere (by position among the
/// current members); grey for someone who left.
Color _colorOf(GroupDetails details, String userId) {
  final i = details.currentMembers.indexWhere((m) => m.userId == userId);
  return i < 0 ? AppColors.textSecondary : memberColor(i);
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: danger
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

void _showMessage(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
