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
        Text('Grup oluştur', style: AppTextStyles.sectionTitle),
        const SizedBox(height: 4),
        Text(
          'Ev veya yurt odası için bir grup kur, arkadaşlarını davet et.',
          style: AppTextStyles.small,
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        LabeledSection(
          label: 'Grup adı',
          gap: 6,
          child: TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: 'Örn. Kuzeykent Evi'),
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
          child: Text(_saving ? 'Oluşturuluyor…' : 'Oluştur'),
        ),
      ],
    );
  }

  Widget _buildCreated(Group group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${group.name} hazır', style: AppTextStyles.sectionTitle),
        const SizedBox(height: 4),
        Text(
          'Ev arkadaşların bu kodla "Kodla katıl" diyerek gruba girebilir.',
          style: AppTextStyles.small,
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        InviteCodeCard(group: group),
        const SizedBox(height: AppSpacing.sectionGap),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tamam'),
        ),
      ],
    );
  }
}
