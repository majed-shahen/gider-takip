import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../../auth/data/auth_validators.dart';
import '../../../auth/providers/auth_provider.dart';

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
    text: ref.read(authProvider)?.displayName ?? '',
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    ref.read(authProvider.notifier).updateDisplayName(_nameController.text);
    Navigator.of(context).pop();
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
              FilledButton(onPressed: _save, child: const Text('Kaydet')),
            ],
          ),
        ),
      ),
    );
  }
}
