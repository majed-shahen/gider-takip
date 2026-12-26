import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../data/group.dart';
import '../../data/groups_repository.dart';
import '../../providers/groups_providers.dart';
import 'invite_code_card.dart';
import '../../../../core/l10n/l10n.dart';

/// "Grup oluştur": a name, then the new group's invite code to share.
Future<void> showCreateGroupSheet(BuildContext context) =>
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => const CreateGroupSheet(),
    );

class CreateGroupSheet extends ConsumerStatefulWidget {
  const CreateGroupSheet({super.key});

  @override
  ConsumerState<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<CreateGroupSheet> {
  final _nameController = TextEditingController();
  bool _saving = false;
  String? _error;

  /// Set once the group exists: the sheet then shows its code.
  Group? _created;

  bool get _canSave => _nameController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_saving || !_canSave) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final group = await ref
          .read(myGroupsProvider.notifier)
          .create(_nameController.text);
      if (mounted) setState(() => _created = group);
    } catch (error) {
      // Logged by the repository; the sheet stays so the name isn't lost.
      if (mounted) {
        setState(() {
          _saving = false;
          _error = groupErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    // Keyboard and navigation bar space: showAppBottomSheet.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: created == null ? _buildForm() : _buildCreated(created),
    );
  }

  Widget _buildForm() {
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.groupCreate, style: AppTextStyles.sectionTitle),
        const SizedBox(height: 4),
        Text(context.l10n.groupCreateInfo, style: AppTextStyles.small),
        const SizedBox(height: AppSpacing.sectionGap),
        LabeledSection(
          label: context.l10n.groupNameLabel,
          gap: 6,
          child: TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(hintText: context.l10n.groupNameHint),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _create(),
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        if (error != null) ...[
          Text(
            error,
            style: AppTextStyles.small.copyWith(color: AppColors.danger),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: _saving || !_canSave ? null : _create,
          child: Text(
            _saving
                ? context.l10n.groupCreating
                : context.l10n.groupCreateAction,
          ),
        ),
      ],
    );
  }

  Widget _buildCreated(Group group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.groupReady(group.name),
          style: AppTextStyles.sectionTitle,
        ),
        const SizedBox(height: 4),
        Text(context.l10n.groupInviteInfo, style: AppTextStyles.small),
        const SizedBox(height: AppSpacing.sectionGap),
        InviteCodeCard(group: group),
        const SizedBox(height: AppSpacing.sectionGap),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonOk),
        ),
      ],
    );
  }
}
