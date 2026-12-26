import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/save_button.dart';
import '../../data/group.dart';
import 'member_avatars.dart';
import '../../../../core/l10n/l10n.dart';

/// Task 38: one checkbox row per current member of a group ("Kişi…" on a
/// receipt item, "Kişiye özel" on Gider Ekle). [me] is marked "(sen)".
class MemberChecklist extends StatelessWidget {
  const MemberChecklist({
    super.key,
    required this.members,
    required this.me,
    required this.selected,
    required this.onToggle,
  });

  final List<GroupMember> members;
  final String me;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, m) in members.indexed)
          CheckboxListTile(
            value: selected.contains(m.userId),
            onChanged: (_) => onToggle(m.userId),
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.primary,
            secondary: MemberAvatar(name: m.displayName, color: memberColor(i)),
            title: Text(
              m.userId == me
                  ? context.l10n.memberYou(m.displayName)
                  : m.displayName,
              style: AppTextStyles.bodyStrong,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

/// "Kimin için?": pick the members a receipt item is for. Returns the
/// picked user ids (in member order), or null when closed without "Tamam".
Future<List<String>?> showMemberPickerSheet(
  BuildContext context, {
  required GroupDetails group,
  required String me,
  List<String>? initial,
}) {
  return showAppBottomSheet<List<String>>(
    context: context,
    builder: (_) =>
        _MemberPickerSheet(group: group, me: me, initial: initial ?? const []),
  );
}

class _MemberPickerSheet extends StatefulWidget {
  const _MemberPickerSheet({
    required this.group,
    required this.me,
    required this.initial,
  });

  final GroupDetails group;
  final String me;
  final List<String> initial;

  @override
  State<_MemberPickerSheet> createState() => _MemberPickerSheetState();
}

class _MemberPickerSheetState extends State<_MemberPickerSheet> {
  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final members = widget.group.currentMembers;
    return SingleChildScrollView(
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
            context.l10n.memberPickerTitle,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 4),
          Text(context.l10n.memberPickerInfo, style: AppTextStyles.small),
          const SizedBox(height: 8),
          MemberChecklist(
            members: members,
            me: widget.me,
            selected: _selected,
            onToggle: (id) => setState(
              () => _selected.contains(id)
                  ? _selected.remove(id)
                  : _selected.add(id),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(
            label: context.l10n.commonOk,
            saving: false,
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.of(context).pop([
                    for (final m in members)
                      if (_selected.contains(m.userId)) m.userId,
                  ]),
          ),
        ],
      ),
    );
  }
}
