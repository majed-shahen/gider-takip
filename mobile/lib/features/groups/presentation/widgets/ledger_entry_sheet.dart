import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/amount_input_card.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../../core/widgets/segmented_toggle.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/groups_repository.dart';
import '../../data/ledger.dart';
import '../../providers/groups_providers.dart';
import '../../../../core/l10n/l10n.dart';

/// "+ Satır ekle" in a Hesap defteri (task 42), or my unpaid manual line
/// ([existing]) to edit or delete. Both people see the line.
Future<void> showLedgerEntrySheet(
  BuildContext context, {
  required LedgerKey ledgerKey,
  required String otherName,
  LedgerLine? existing,
}) => showAppBottomSheet<void>(
  context: context,
  builder: (_) => _LedgerEntrySheet(
    ledgerKey: ledgerKey,
    otherName: otherName,
    existing: existing,
  ),
);

/// The two directions of a manual line.
String get theyOweMeLabel => currentL10n.ledgerTheyOweMe;
String get iOweThemLabel => currentL10n.ledgerIOweThem;

class _LedgerEntrySheet extends ConsumerStatefulWidget {
  const _LedgerEntrySheet({
    required this.ledgerKey,
    required this.otherName,
    this.existing,
  });

  final LedgerKey ledgerKey;
  final String otherName;
  final LedgerLine? existing;

  @override
  ConsumerState<_LedgerEntrySheet> createState() => _LedgerEntrySheetState();
}

class _LedgerEntrySheetState extends ConsumerState<_LedgerEntrySheet> {
  late final String _me = ref.read(authProvider)?.id ?? '';
  late int _amountKurus = widget.existing?.amountKurus ?? 0;
  late bool _iAmCreditor = widget.existing?.owedToMe(_me) ?? true;
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late final _note = TextEditingController(text: widget.existing?.label);
  bool _saving = false;
  String? _error;

  /// The longest note the database takes (ledger_entries.note).
  static const _maxNote = 200;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await work();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = groupErrorMessage(error);
        });
      }
    }
  }

  Future<void> _save() => _run(
    () => saveLedgerEntry(
      ref,
      widget.ledgerKey,
      id: widget.existing?.entryId,
      iAmCreditor: _iAmCreditor,
      amountKurus: _amountKurus,
      note: _note.text.trim(),
      date: _date,
    ),
  );

  Future<void> _delete() async {
    final id = widget.existing?.entryId;
    if (id == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: context.l10n.ledgerDeleteQuestion,
      message: context.l10n.ledgerDeleteInfo,
      action: context.l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;
    await _run(() => deleteLedgerEntry(ref, id));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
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
            editing ? context.l10n.ledgerEditLine : context.l10n.ledgerAddLine,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 4),
          Text(widget.otherName, style: AppTextStyles.small),
          const SizedBox(height: AppSpacing.sectionGap),
          AmountInputCard(
            initialKurus: _amountKurus,
            onChanged: (kurus) => setState(() => _amountKurus = kurus),
          ),
          SizedBox(height: AppSpacing.sectionGap),
          SegmentedToggle<bool>(
            options: [(true, theyOweMeLabel), (false, iOweThemLabel)],
            selected: _iAmCreditor,
            onChanged: (v) => setState(() => _iAmCreditor = v),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          TextField(
            controller: _note,
            maxLength: _maxNote,
            decoration: InputDecoration(
              labelText: context.l10n.commonNote,
              hintText: context.l10n.ledgerNoteHint,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickDate,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_outlined,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(formatDate(_date), style: AppTextStyles.body),
                  ),
                  Text(context.l10n.commonChange, style: AppTextStyles.link),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(
            onPressed: _amountKurus > 0 ? _save : null,
            saving: _saving,
            errorText: _error,
          ),
          if (editing) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _saving ? null : _delete,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(context.l10n.ledgerDeleteLine),
            ),
          ],
        ],
      ),
    );
  }
}
