import 'package:flutter/material.dart';

import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../data/group.dart';
import '../../../../core/l10n/l10n.dart';

/// Who pays a shared recurring item: [pickedId] if that person is still a
/// current member of [group], otherwise me (the default).
String payerOrMe(GroupDetails group, String? pickedId, String myId) =>
    group.isCurrentMember(pickedId) ? pickedId! : myId;

/// "Kim ödüyor?": one chip per current member of [group] ("Sen" for me).
class PayerPicker extends StatelessWidget {
  const PayerPicker({
    super.key,
    required this.group,
    required this.myId,
    required this.selectedId,
    required this.onSelected,
  });

  final GroupDetails group;
  final String myId;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return LabeledSection(
      label: context.l10n.payerWho,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in group.currentMembers)
            CategoryChip(
              label: m.userId == myId ? context.l10n.commonYou : m.displayName,
              selected: m.userId == selectedId,
              onTap: () => onSelected(m.userId),
            ),
        ],
      ),
    );
  }
}

/// "Ahmet öder" / "Sen ödersin", or null when the payer left the group (or
/// their account is gone).
String? payerLabel(GroupDetails group, String? payerId, String? myId) {
  if (!group.isCurrentMember(payerId)) return null;
  if (payerId == myId) return currentL10n.payerYou;
  return currentL10n.payerName(group.memberOf(payerId)!.displayName);
}

/// Shown instead of [payerLabel] when the payer left: the item is not
/// recorded until the owner picks a new payer.
String get payerLeftLabel => currentL10n.payerLeft;
