import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../providers/language_provider.dart';

/// A language's own name ("Türkçe", "English"): the same in every language,
/// so anyone finds theirs.
String languageName(BuildContext context, AppLanguage language) =>
    switch (language) {
      AppLanguage.tr => context.l10n.languageTurkish,
      AppLanguage.en => context.l10n.languageEnglish,
    };

/// "Dil" in Profil (task 51): the languages, the current one checked. A
/// choice applies at once; if the profile can't be saved, a SnackBar says
/// so (the phone keeps the choice).
Future<void> showLanguageSheet(BuildContext context) =>
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => const _LanguageSheet(),
    );

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    AppLanguage language,
  ) async {
    // Read before closing: the sheet's ref can't be used after that.
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(appLanguageProvider.notifier);
    Navigator.of(context).pop();
    final saved = await notifier.choose(language);
    if (!saved) {
      messenger
        ..hideCurrentSnackBar()
        // currentL10n: the sheet is closed, and this is the new language.
        ..showSnackBar(
          SnackBar(content: Text(currentL10n.profileLanguageSaveFailed)),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appLanguageProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.sectionGap,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.profileLanguage, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 8),
          for (final language in AppLanguage.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                languageName(context, language),
                style: AppTextStyles.bodyStrong,
              ),
              trailing: language == current
                  ? const Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: language == current
                  ? () => Navigator.of(context).pop()
                  : () => _choose(context, ref, language),
            ),
        ],
      ),
    );
  }
}
