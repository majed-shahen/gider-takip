import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/group.dart';
import '../../providers/groups_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// A group's invite code in large letters, with "Kopyala" (clipboard) and
/// "Paylaş" (the phone's share sheet).
class InviteCodeCard extends ConsumerWidget {
  const InviteCodeCard({super.key, required this.group});

  final Group group;

  static const double _letterSpacing = 6;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: group.inviteCode));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.inviteCopied)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.inviteCode,
            style: AppTextStyles.label.copyWith(color: AppColors.primaryDark),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          SelectableText(
            group.inviteCode,
            textAlign: TextAlign.center,
            style: AppTextStyles.amountMedium.copyWith(
              color: AppColors.primaryDark,
              letterSpacing: _letterSpacing,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(context.l10n.inviteCopy),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () =>
                      ref.read(shareTextProvider)(inviteShareText(group)),
                  icon: const Icon(Icons.share_outlined),
                  label: Text(context.l10n.inviteShare),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
