import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../../auth/data/auth_validators.dart';
import '../../providers/profile_providers.dart';
import 'save_button.dart';

/// "Düzenle" on the Profil card: change the display name.
Future<void> showEditNameSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _EditNameSheet(),
  );
}

class _EditNameSheet extends ConsumerStatefulWidget {
  const _EditNameSheet();

  @override
  ConsumerState<_EditNameSheet> createState() => _EditNameSheetState();
}

class _EditNameSheetState extends ConsumerState<_EditNameSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: ref.read(displayNameProvider),
  );
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Writes to public.profiles; the sheet closes only once it's saved.
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final saved = await ref
        .read(profileProvider.notifier)
        .updateDisplayName(_nameController.text);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPaddingH,
          0,
          AppSpacing.screenPaddingH,
          AppSpacing.sectionGap,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Adını düzenle', style: AppTextStyles.sectionTitle),
              const SizedBox(height: AppSpacing.sectionGap),
              LabeledTextField(
                label: 'Ad',
                controller: _nameController,
                validator: validateName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              SaveButton(onPressed: _save, saving: _saving, failed: _failed),
            ],
          ),
        ),
      ),
    );
  }
}
