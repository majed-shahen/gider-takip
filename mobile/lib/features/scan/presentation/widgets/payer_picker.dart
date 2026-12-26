import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../groups/data/group.dart';
import '../../../groups/presentation/widgets/member_avatars.dart';
import '../../../../core/l10n/l10n.dart';

/// Task 44: who paid the receipt, picked on the "Kim ödedi?" sheet. A
/// person always comes with their group (the receipt goes to it).
typedef PayerChoice = ({String groupId, String userId});

/// "Ödeyen: Sen ▼", full width under the receipt card.
class PayerButton extends StatelessWidget {
  const PayerButton({super.key, required this.name, required this.onTap});

  /// "Sen" or the payer's name.
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Text(context.l10n.receiptPayerPrefix, style: AppTextStyles.label),
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.bodyStrong,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.expand_more,
                color: AppColors.textSecondary,
                semanticLabel: context.l10n.receiptPickPayer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Kim ödedi?": every group I'm in, then its current members (me as
/// "Sen"). [selected] is ticked. Null when closed without a pick.
Future<PayerChoice?> showPayerPickerSheet(
  BuildContext context, {
  required List<GroupDetails> groups,
  required String me,
  PayerChoice? selected,
}) {
  return showAppBottomSheet<PayerChoice>(
    context: context,
    builder: (sheetContext) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sheetContext.l10n.receiptWhoPaid,
            style: AppTextStyles.sectionTitle,
          ),
          for (final g in groups) ...[
            const SizedBox(height: 12),
            Text(g.group.name, style: AppTextStyles.label),
            for (final (i, m) in g.currentMembers.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: MemberAvatar(
                  name: m.displayName,
                  color: memberColor(i),
                ),
                title: Text(
                  m.userId == me ? sheetContext.l10n.commonYou : m.displayName,
                  style: AppTextStyles.bodyStrong,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing:
                    selected?.groupId == g.group.id &&
                        selected?.userId == m.userId
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () =>
                    Navigator.of(sheetContext)
                        .pop((groupId: g.group.id, userId: m.userId)),
              ),
          ],
        ],
      ),
    ),
  );
}
