import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../bills/providers/bills_providers.dart';
import '../../data/group.dart';
import '../../data/groups_repository.dart';
import '../../providers/groups_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// "Kodla katıl". Returns the group and whether you were already in it, or
/// null when closed without joining.
Future<(Group, JoinResult)?> showJoinGroupSheet(BuildContext context) =>
    showAppBottomSheet<(Group, JoinResult)>(
      context: context,
      builder: (_) => const JoinGroupSheet(),
    );

class JoinGroupSheet extends ConsumerStatefulWidget {
  const JoinGroupSheet({super.key});

  @override
  ConsumerState<JoinGroupSheet> createState() => _JoinGroupSheetState();
}

class _JoinGroupSheetState extends ConsumerState<JoinGroupSheet> {
  final _codeController = TextEditingController();
  bool _joining = false;
  String? _error;

  static const double _letterSpacing = 4;

  bool get _complete => _codeController.text.length == inviteCodeLength;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (_joining || !_complete) return;
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(myGroupsProvider.notifier)
          .join(_codeController.text);
      // The new group's bills and recurring items show up on Faturalar.
      ref.invalidate(billsProvider);
      ref.invalidate(recurringExpensesProvider);
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (mounted) {
        setState(() {
          _joining = false;
          _error = groupErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    // Keyboard and navigation bar space: showAppBottomSheet.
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
            context.l10n.groupJoinWithCode,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 4),
          Text(context.l10n.groupJoinInfo, style: AppTextStyles.small),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: context.l10n.inviteCode,
            gap: 6,
            child: TextField(
              controller: _codeController,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: const [InviteCodeFormatter()],
              style: AppTextStyles.sectionTitle.copyWith(
                letterSpacing: _letterSpacing,
              ),
              decoration: const InputDecoration(hintText: 'K7M2QX'),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _join(),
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
            onPressed: _joining || !_complete ? null : _join,
            child: Text(
              _joining
                  ? context.l10n.groupJoining
                  : context.l10n.groupJoinAction,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps only what can be in an invite code: upper case, no spaces, no
/// 0/O/1/I, at most 6 characters ("k7m 2qx" → "K7M2QX").
class InviteCodeFormatter extends TextInputFormatter {
  const InviteCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var code = normalizeInviteCode(newValue.text);
    if (code.length > inviteCodeLength) {
      code = code.substring(0, inviteCodeLength);
    }
    return TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }
}
