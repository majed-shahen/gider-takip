import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../data/data_reset_repository.dart';
import '../../providers/profile_providers.dart';

/// What "Her şeyi sıfırla" asks the user to type.
const resetConfirmWord = 'SIFIRLA';

const _resetDoneMessage = 'Verilerin sıfırlandı.';

const _personalResetMessage =
    'Silinecek: kişisel harcamaların, faturaların, tekrarlanan giderlerin, '
    'bütçe limitlerin, aylık gelirin ve fişlerin (fotoğraflarıyla).\n\n'
    'Kalacak: hesabın, adın, grupların ve ortak harcamalar. Ortak ürünlü '
    'fişlerin yalnızca ortak kısmı kalır.';

/// The Turkish message for a failed reset.
String resetErrorMessage(Object error) => switch (error) {
  SettleBeforeReset(:final groupName) => settleBeforeResetMessage(groupName),
  PendingApprovalsBeforeReset(:final groupName) =>
    pendingApprovalsBeforeResetMessage(groupName),
  _ => saveErrorMessageFor(error),
};

void _showSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// "Harcamalarımı sıfırla" (warning) and "Her şeyi sıfırla" (danger).
class ResetButtons extends StatelessWidget {
  const ResetButtons({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PersonalResetButton(),
        SizedBox(height: 10),
        _EverythingResetButton(),
      ],
    );
  }
}

/// An outlined button in [color] (text) and [border].
class _ResetButton extends StatelessWidget {
  const _ResetButton({
    required this.label,
    required this.onPressed,
    required this.color,
    required this.border,
  });

  static const double _height = 50;

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(_height),
        foregroundColor: color,
        side: BorderSide(color: border, width: 1.5),
        textStyle: AppTextStyles.bodyBold,
      ),
      child: Text(label),
    );
  }
}

class _PersonalResetButton extends ConsumerStatefulWidget {
  const _PersonalResetButton();

  @override
  ConsumerState<_PersonalResetButton> createState() =>
      _PersonalResetButtonState();
}

class _PersonalResetButtonState extends ConsumerState<_PersonalResetButton> {
  bool _busy = false;

  Future<void> _reset() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Emin misin?',
      message: _personalResetMessage,
      action: 'Sıfırla',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    String message;
    try {
      await resetMyData(ref, everything: false);
      message = _resetDoneMessage;
    } catch (error) {
      message = resetErrorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _showSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return _ResetButton(
      label: _busy ? 'Sıfırlanıyor…' : 'Harcamalarımı sıfırla',
      onPressed: _busy ? null : _reset,
      color: AppColors.warningText,
      border: AppColors.warning,
    );
  }
}

class _EverythingResetButton extends ConsumerWidget {
  const _EverythingResetButton();

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    // A balance that isn't 0: say which group, and do nothing else.
    try {
      checkCanResetEverything(ref);
    } on SettleBeforeReset catch (error) {
      _showSnackBar(context, resetErrorMessage(error));
      return;
    }
    final done = await showAppBottomSheet<bool>(
      context: context,
      builder: (_) => const _ResetEverythingSheet(),
    );
    if (done == true && context.mounted) {
      _showSnackBar(context, _resetDoneMessage);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _ResetButton(
      label: 'Her şeyi sıfırla',
      onPressed: () => _start(context, ref),
      color: AppColors.dangerText,
      border: AppColors.dangerBorder,
    );
  }
}

/// The strong warning: the button works only after typing "SIFIRLA".
class _ResetEverythingSheet extends ConsumerStatefulWidget {
  const _ResetEverythingSheet();

  @override
  ConsumerState<_ResetEverythingSheet> createState() =>
      _ResetEverythingSheetState();
}

class _ResetEverythingSheetState extends ConsumerState<_ResetEverythingSheet> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _confirmed => _controller.text.trim() == resetConfirmWord;

  @override
  void initState() {
    super.initState();
    // Enable or disable the button as the user types.
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await resetMyData(ref, everything: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = resetErrorMessage(error);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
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
            'Her şeyi sıfırla',
            style: AppTextStyles.sectionTitle.copyWith(
              color: AppColors.dangerText,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Bu geri alınamaz. Kişisel harcamaların, faturaların, '
              'tekrarlanan giderlerin, bütçe limitlerin, aylık gelirin ve '
              'fişlerin silinir; ayrıca tüm gruplarından ayrılırsın.\n\n'
              'Grup kurucusuysan kuruculuk en eski üyeye geçer; son üyeysen '
              'grup kapanır. Geçmiş ortak harcamalar diğer üyelerde kalır, '
              'adın "ayrıldı" olarak görünür.\n\n'
              'Hesabın ve adın kalır.',
              style: AppTextStyles.body.copyWith(color: AppColors.dangerText),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledTextField(
            label: 'Onaylamak için $resetConfirmWord yaz',
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            hint: resetConfirmWord,
            textInputAction: TextInputAction.done,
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
            onPressed: _confirmed && !_busy ? _reset : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.surface,
            ),
            child: Text(_busy ? 'Sıfırlanıyor…' : 'Her şeyi sıfırla'),
          ),
        ],
      ),
    );
  }
}
