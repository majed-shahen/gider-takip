import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../providers/bank_providers.dart';

/// "SMS yapıştır": works without the SMS permission (and on any phone).
/// Returns [PasteResult.added] when a purchase was added.
Future<PasteResult?> showPasteSmsSheet(BuildContext context) =>
    showAppBottomSheet<PasteResult>(
      context: context,
      builder: (_) => const PasteSmsSheet(),
    );

class PasteSmsSheet extends ConsumerStatefulWidget {
  const PasteSmsSheet({super.key});

  @override
  ConsumerState<PasteSmsSheet> createState() => _PasteSmsSheetState();
}

class _PasteSmsSheetState extends ConsumerState<PasteSmsSheet> {
  final _controller = TextEditingController();
  bool _reading = false;
  String? _message;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    setState(() {
      _reading = true;
      _message = null;
    });
    PasteResult? result;
    String? error;
    try {
      result = await ref
          .read(bankTransactionsProvider.notifier)
          .addPasted(text);
    } on Object catch (e) {
      error = saveErrorMessageFor(e);
    }
    if (!mounted) return;
    // The message isn't kept: cleared as soon as it's read.
    _controller.clear();
    if (result == PasteResult.added) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      _reading = false;
      _message = error ?? result?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPaddingH,
        0,
        AppSpacing.screenPaddingH,
        AppSpacing.screenPaddingH,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('SMS yapıştır', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(
            'Banka mesajını buraya yapıştır. Mesaj sadece telefonunda okunur '
            've saklanmaz; şifreler ve numaralar alınmaz.',
            style: AppTextStyles.small,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: 'Banka SMS metni'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              style: AppTextStyles.small.copyWith(color: AppColors.dangerText),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _reading ? null : _read,
            child: Text(_reading ? 'Okunuyor…' : 'Oku'),
          ),
        ],
      ),
    );
  }
}
