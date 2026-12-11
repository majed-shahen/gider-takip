import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/text_utils.dart';
import '../../data/group.dart';

/// Avatar colors, picked by a member's position in the group (Groups
/// mockup: green, blue, brown…), so each member keeps their color.
final _avatarColors = [
  AppColors.primary,
  CategoryColor.fatura.text,
  CategoryColor.yemeIcme.text,
  CategoryColor.ulasim.text,
  CategoryColor.eglence.text,
];

/// The color of the member at [index] in a group.
Color memberColor(int index) => _avatarColors[index % _avatarColors.length];

/// A member's round avatar: their initial in white on [color].
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.name,
    required this.color,
    this.size = defaultSize,
    this.outlined = false,
  });

  final String name;
  final Color color;
  final double size;

  /// A white ring, for avatars overlapping each other.
  final bool outlined;

  static const double defaultSize = 30;
  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : trUpper(name.characters.first);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: outlined
            ? Border.all(color: AppColors.surface, width: _ring)
            : null,
      ),
      child: Text(
        initial,
        style: AppTextStyles.small.copyWith(
          color: AppColors.surface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Overlapping avatars of [members] and their names: "Majed, Ahmet, Yusuf".
class MemberAvatarRow extends StatelessWidget {
  const MemberAvatarRow({super.key, required this.members});

  final List<GroupMember> members;

  static const double _overlap = 12;
  static const int _maxAvatars = 4;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(_maxAvatars).toList();
    const size = MemberAvatar.defaultSize;
    return Row(
      children: [
        SizedBox(
          width: size + (shown.length - 1) * (size - _overlap),
          height: size,
          child: Stack(
            children: [
              for (final (i, m) in shown.indexed)
                Positioned(
                  left: i * (size - _overlap),
                  child: MemberAvatar(
                    name: m.displayName,
                    color: memberColor(i),
                    outlined: i > 0,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            members.map((m) => m.displayName).join(', '),
            style: AppTextStyles.labelRegular.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
