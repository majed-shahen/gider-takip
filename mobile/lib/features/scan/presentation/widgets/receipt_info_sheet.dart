import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/labeled_section.dart';
import '../../../../core/widgets/save_button.dart';
import '../../../../core/l10n/l10n.dart';

/// Shop name and date of a receipt, as edited in the "Fiş bilgileri" sheet.
typedef ReceiptInfo = ({String merchant, DateTime? date});

/// Tapping the receipt card on Tarama Sonucu. Returns null when closed
/// without saving.
Future<ReceiptInfo?> showReceiptInfoSheet(
  BuildContext context, {
  required String merchant,
  required DateTime? date,
}) {
  return showAppBottomSheet<ReceiptInfo>(
    context: context,
    builder: (_) => ReceiptInfoSheet(merchant: merchant, date: date),
  );
}

class ReceiptInfoSheet extends StatefulWidget {
  const ReceiptInfoSheet({super.key, required this.merchant, this.date});

  final String merchant;

  /// Null: the receipt showed no date.
  final DateTime? date;

  @override
  State<ReceiptInfoSheet> createState() => _ReceiptInfoSheetState();
}

class _ReceiptInfoSheetState extends State<ReceiptInfoSheet> {
  late final _merchant = TextEditingController(text: widget.merchant);
  late DateTime? _date = widget.date;
  late final _dateText = TextEditingController(text: _dateLabel(widget.date));

  /// Receipts older than this are surely a typo (same rule as the
  /// scan-receipt function).
  static final _earliest = DateTime(2000);

  static String _dateLabel(DateTime? date) =>
      date == null ? '' : formatDate(date);

  @override
  void dispose() {
    _merchant.dispose();
    _dateText.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: current == null || current.isAfter(today) ? today : current,
      firstDate: _earliest,
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      // Keep the printed time of day; 12:00 when there was none.
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current?.hour ?? 12,
        current?.minute ?? 0,
      );
      _dateText.text = _dateLabel(_date);
    });
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _merchant.text.trim().isNotEmpty;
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
            context.l10n.receiptInfoTitle,
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 16),
          LabeledSection(
            label: context.l10n.receiptShop,
            gap: 6,
            child: TextField(
              controller: _merchant,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: context.l10n.receiptShopHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: context.l10n.commonDate,
            gap: 6,
            child: TextField(
              controller: _dateText,
              readOnly: true,
              decoration: InputDecoration(
                hintText: context.l10n.receiptNoDateHint,
              ),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          SaveButton(
            onPressed: canSave
                ? () =>
                      Navigator.of(context)
                          .pop((merchant: _merchant.text.trim(), date: _date))
                : null,
            saving: false,
          ),
        ],
      ),
    );
  }
}
