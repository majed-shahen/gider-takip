import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../providers/profile_providers.dart';
import 'save_button.dart';

/// "Aylık gelir (maaş)": change the monthly income.
Future<void> showEditIncomeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _EditIncomeSheet(),
  );
}

class _EditIncomeSheet extends ConsumerStatefulWidget {
  const _EditIncomeSheet();

  @override
  ConsumerState<_EditIncomeSheet> createState() => _EditIncomeSheetState();
}

class _EditIncomeSheetState extends ConsumerState<_EditIncomeSheet> {
  late int _incomeKurus = ref.read(monthlyIncomeProvider);
  bool _saving = false;
  bool _failed = false;

  /// Writes to public.profiles; the sheet closes only once it's saved.
  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await ref
        .read(profileProvider.notifier)
        .updateMonthlyIncome(_incomeKurus);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Aylık gelir', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 4),
            Text(
              'Ana sayfadaki "Bu ay kalan" bu tutara göre hesaplanır.',
              style: AppTextStyles.small,
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            AmountInputCard(
              initialKurus: _incomeKurus,
              onChanged: (kurus) => setState(() => _incomeKurus = kurus),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            SaveButton(
              onPressed: _incomeKurus > 0 ? _save : null,
              saving: _saving,
              failed: _failed,
            ),
          ],
        ),
      ),
    );
  }
}
