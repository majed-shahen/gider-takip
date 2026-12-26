import 'package:flutter/material.dart';

import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../data/group.dart';
import '../../../../core/l10n/l10n.dart';

/// The group a shared expense, receipt part or bill goes to: the one picked
/// ([pickedId]), or the only group. Null when there is no group or none is
/// picked yet among several.
GroupDetails? chosenGroup(List<GroupDetails> groups, String? pickedId) {
  if (groups.isEmpty) return null;
  if (groups.length == 1) return groups.single;
  for (final g in groups) {
    if (g.group.id == pickedId) return g;
  }
  return null;
}

/// "Hangi grup?": one chip per group. Shown only with two or more groups
/// (with one, [chosenGroup] picks it).
class GroupPicker extends StatelessWidget {
  const GroupPicker({
    super.key,
    required this.groups,
    required this.selected,
    required this.onSelected,
  });

  final List<GroupDetails> groups;
  final GroupDetails? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    if (groups.length < 2) return const SizedBox.shrink();
    return LabeledSection(
      label: context.l10n.groupWhich,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final g in groups)
            CategoryChip(
              label: g.group.name,
              selected: g.group.id == selected?.group.id,
              onTap: () => onSelected(g.group.id),
            ),
        ],
      ),
    );
  }
}
