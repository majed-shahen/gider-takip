import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/expense.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/amount_input_card.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/category_chip.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/labeled_section.dart';
import '../../../core/widgets/owner_toggle.dart';
import '../../../core/widgets/save_button.dart';
import '../../bills/data/bill.dart';
import '../../bills/data/bill_duplicates.dart';
import '../../bills/providers/bills_providers.dart';
import '../../groups/data/group.dart';
import '../../groups/data/groups_repository.dart';
import '../../groups/presentation/widgets/group_picker.dart';
import '../../groups/providers/groups_providers.dart';
import '../data/bill_draft.dart';
import '../providers/scan_providers.dart';
import 'widgets/receipt_photo_viewer.dart';
import 'widgets/scan_photo_thumbnail.dart';
import 'widgets/switch_document_button.dart';
import '../../../core/widgets/large_amount_dialog.dart';

/// "Faturayı kontrol et" (task 32): a utility bill read by the AI. The user
/// corrects it and saves it as an unpaid bill in Faturalar (personal or a
/// group's), with the photo as proof.
class BillResultScreen extends ConsumerStatefulWidget {
  const BillResultScreen({super.key});

  @override
  ConsumerState<BillResultScreen> createState() => _BillResultScreenState();
}

class _BillResultScreenState extends ConsumerState<BillResultScreen> {
  /// Null when the screen was opened without a scanned bill.
  BillDraft? _draft;
  late final TextEditingController _companyController;
  late final TextEditingController _dueDateController;
  bool _saving = false;
  String? _saveError;

  /// "Kime ait?"
  ExpenseOwner _owner = ExpenseOwner.me;
  String? _groupId;

  /// The mockup's gap between blocks.
  static const double _gap = 16;

  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  bool get _isShared => _owner == ExpenseOwner.shared && _groups.isNotEmpty;

  /// The group of a shared bill; null for a personal one, or while none is
  /// picked among several groups.
  GroupDetails? get _group => _isShared ? chosenGroup(_groups, _groupId) : null;

  String? _blockReason(BillDraft draft) =>
      draft.blockReason ??
      (_isShared && _group == null ? 'Ortak fatura için bir grup seç.' : null);

  @override
  void initState() {
    super.initState();
    final scan = ref.read(scanControllerProvider);
    _draft = scan is BillFound ? BillDraft.fromScan(scan.bill) : null;
    _companyController = TextEditingController(text: _draft?.company ?? '');
    final due = _draft?.dueDate;
    _dueDateController = TextEditingController(
      text: due == null ? '' : formatTrDate(due),
    );
    if (_draft == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.scan);
      });
    }
  }

  @override
  void dispose() {
    _companyController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  void _update(BillDraft draft) => setState(() {
    _draft = draft;
    _saveError = null;
  });

  Future<void> _pickDueDate(BillDraft draft) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: draft.dueDate ?? today,
      firstDate: DateTime(today.year - 1, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null || !mounted) return;
    _dueDateController.text = formatTrDate(picked);
    _update(_draft!.withDueDate(picked));
  }

  /// One month back or forward; from "Seçilmedi" it starts at this month.
  void _stepPeriod(BillDraft draft, int months) {
    final now = DateTime.now();
    final current = draft.periodMonth ?? DateTime(now.year, now.month);
    _update(
      draft.withPeriod(
        draft.periodMonth == null
            ? current
            : DateTime(current.year, current.month + months),
      ),
    );
  }

  Future<bool> _confirmDiscard() => showConfirmDialog(
    context,
    title: 'Değişiklikler kaydedilmedi',
    message: 'Çıkarsan yaptığın düzeltmeler silinir.',
    action: 'Çık',
    danger: true,
  );

  Future<void> _save(BillDraft draft) async {
    if (_saving) return;
    final scan = ref.read(scanControllerProvider);
    if (scan is! BillFound) return;
    final groupId = _isShared ? _group?.group.id : null;
    final candidate = draft.toBill(
      id: scan.billId,
      imagePath: scan.imagePath,
      groupId: groupId,
    );
    if (!await confirmLargeAmount(context, candidate.amountKurus) || !mounted) {
      return;
    }

    // The same bill scanned twice: ask before saving a second one.
    final List<Bill> bills;
    try {
      bills = await ref.read(billsProvider.future);
    } catch (_) {
      // Not loaded (e.g. offline): the save itself will report it.
      return _saveChecked(draft, groupId, candidate);
    }
    if (!mounted) return;
    final duplicate = findDuplicateBill(bills, candidate);
    if (duplicate != null) {
      final saveAnyway = await showConfirmDialog(
        context,
        title: 'Bu fatura zaten kayıtlı',
        message:
            '${billSummary(duplicate)} Faturalar\'da var. '
            'Yine de kaydedilsin mi?',
        action: 'Yine de kaydet',
      );
      if (!saveAnyway || !mounted) return;
    }
    await _saveChecked(draft, groupId, candidate);
  }

  Future<void> _saveChecked(
    BillDraft draft,
    String? groupId,
    Bill candidate,
  ) async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(scanControllerProvider.notifier)
          .saveBill(draft, groupId: groupId);
    } catch (error) {
      // Logged by the repository; the review stays so nothing is lost.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = groupErrorMessage(error);
      });
      return;
    }
    if (!mounted) return;
    // The app-wide ScaffoldMessenger keeps the SnackBar on Faturalar.
    final messenger = ScaffoldMessenger.of(context);
    context.go(AppRoutes.bills);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Fatura kaydedildi · ${candidate.type.label} · '
            '${formatKurus(candidate.amountKurus)}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final scan = ref.watch(scanControllerProvider);
    // Rebuild when the groups load ("Ortak ev" needs a group).
    ref.watch(myGroupsProvider);
    if (draft == null || scan is! ScanWithPhoto) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final blockReason = _blockReason(draft);

    return PopScope(
      canPop: !draft.edited || scan is BillSaved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          // Navigator.pop skips PopScope (only maybePop asks it).
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPaddingH,
                    AppSpacing.screenPaddingTop,
                    AppSpacing.screenPaddingH,
                    _gap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(scan),
                      const SizedBox(height: _gap),
                      _BillBanner(draft: draft),
                      SwitchDocumentButton(
                        label: 'Fiş mi? Fiş olarak kontrol et',
                        onTap: () => ref
                            .read(scanControllerProvider.notifier)
                            .switchToReceipt(draft.toScanned()),
                      ),
                      _typeChips(draft),
                      const SizedBox(height: _gap),
                      LabeledSection(
                        label: 'Şirket',
                        gap: 6,
                        child: TextField(
                          controller: _companyController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Örn. CK Enerji',
                          ),
                          onChanged: (text) =>
                              _update(_draft!.withCompany(text)),
                        ),
                      ),
                      const SizedBox(height: _gap),
                      AmountInputCard(
                        initialKurus: draft.amountKurus ?? 0,
                        onChanged: (kurus) =>
                            _update(_draft!.withAmount(kurus)),
                      ),
                      const SizedBox(height: _gap),
                      _dueDateField(draft),
                      const SizedBox(height: _gap),
                      _periodField(draft),
                      const SizedBox(height: _gap),
                      _ownerSection(),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPaddingH,
                  0,
                  AppSpacing.screenPaddingH,
                  AppSpacing.screenPaddingBottom,
                ),
                child: SaveButton(
                  onPressed: blockReason == null ? () => _save(draft) : null,
                  saving: _saving,
                  errorText: _saveError ?? blockReason,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ScanWithPhoto scan) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.chevron_left,
          semanticLabel: 'Geri',
          // maybePop: PopScope asks first when there are edits.
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Text(
            'Faturayı kontrol et',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        ScanPhotoThumbnail(
          photo: scan.photo,
          label: 'Faturanın fotoğrafı',
          onTap: () => showReceiptPhoto(context, MemoryImage(scan.photo)),
        ),
      ],
    );
  }

  Widget _typeChips(BillDraft draft) {
    return LabeledSection(
      label: 'Tür',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in BillType.values)
            CategoryChip(
              label: type.label,
              selected: type == draft.type,
              onTap: () => _update(_draft!.withType(type)),
            ),
        ],
      ),
    );
  }

  Widget _dueDateField(BillDraft draft) {
    final due = draft.dueDate;
    return LabeledSection(
      label: 'Son ödeme tarihi',
      gap: 6,
      child: TextField(
        controller: _dueDateController,
        readOnly: true,
        decoration: InputDecoration(
          hintText: 'Tarih seç',
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          enabledBorder: due == null
              ? const OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.warning),
                )
              : null,
        ),
        onTap: () => _pickDueDate(draft),
      ),
    );
  }

  Widget _periodField(BillDraft draft) {
    final period = draft.periodMonth;
    return LabeledSection(
      label: 'Dönem',
      gap: 6,
      child: Row(
        children: [
          IconButton(
            onPressed: () => _stepPeriod(draft, -1),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Önceki ay',
          ),
          Expanded(
            child: Text(
              period == null ? 'Seçilmedi' : formatTrMonth(period),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyStrong,
            ),
          ),
          IconButton(
            onPressed: () => _stepPeriod(draft, 1),
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Sonraki ay',
          ),
        ],
      ),
    );
  }

  /// "Kime ait?": Sadece bana / Ortak ev, and the group (as on the bill
  /// sheet in Faturalar).
  Widget _ownerSection() {
    final groupsState = ref.watch(myGroupsProvider);
    final groups = _groups;
    final group = _group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OwnerToggle(
          label: 'Kime ait?',
          selected: _isShared ? _owner : ExpenseOwner.me,
          onChanged: groups.isNotEmpty
              ? (owner) => setState(() {
                  _owner = owner;
                  _saveError = null;
                })
              : null,
          hint: groupsState.isLoading
              ? null
              : groupsState.hasError
              ? 'Gruplar yüklenemedi.'
              : OwnerToggle.noGroupHint,
        ),
        if (_isShared && groups.length > 1) ...[
          const SizedBox(height: _gap),
          GroupPicker(
            groups: groups,
            selected: group,
            onSelected: (id) => setState(() => _groupId = id),
          ),
        ],
        if (_isShared && group != null) ...[
          const SizedBox(height: 8),
          Text(
            '${group.group.name} · ${group.currentMembers.length} kişi · '
            'ödendiğinde eşit bölünür',
            style: AppTextStyles.small,
          ),
        ],
      ],
    );
  }
}

/// What to check: a missing amount or due date first, else the AI note.
class _BillBanner extends StatelessWidget {
  const _BillBanner({required this.draft});

  final BillDraft draft;

  static const double _iconSize = 18;

  @override
  Widget build(BuildContext context) {
    final (text, icon, background, foreground) = switch (draft) {
      _ when draft.dueDateMissing => (
        'Son ödeme tarihi okunamadı. Kaydetmeden önce tarihi seç.',
        Icons.warning_amber_rounded,
        AppColors.warningSoft,
        AppColors.warningTextStrong,
      ),
      _ when draft.amountMissing => (
        'Ödenecek tutar okunamadı. Tutarı gir.',
        Icons.warning_amber_rounded,
        AppColors.warningSoft,
        AppColors.warningTextStrong,
      ),
      _ => (
        'AI faturayı okudu. Kontrol edip düzelt.',
        Icons.auto_awesome_outlined,
        AppColors.primarySoft,
        AppColors.primaryDark,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: _iconSize, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.label.copyWith(
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
