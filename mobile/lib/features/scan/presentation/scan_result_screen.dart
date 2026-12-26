import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/category_chip.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/merchant_logo.dart';
import '../../../core/widgets/owner_toggle.dart';
import '../../../core/widgets/save_button.dart';
import '../../groups/data/group.dart';
import '../../groups/data/groups_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../../groups/presentation/widgets/group_picker.dart';
import '../../groups/presentation/widgets/member_picker.dart';
import '../../groups/providers/groups_providers.dart';
import '../data/receipt_draft.dart';
import '../data/receipt_math.dart';
import '../data/scanned_receipt.dart';
import '../providers/scan_providers.dart';
import 'widgets/category_tag.dart';
import 'widgets/mini_owner_toggle.dart';
import 'widgets/payer_picker.dart';
import 'widgets/person_totals.dart';
import 'widgets/receipt_info_sheet.dart';
import 'widgets/receipt_item_sheet.dart';
import 'widgets/receipt_photo_viewer.dart';
import 'widgets/scan_photo_thumbnail.dart';
import 'widgets/switch_document_button.dart';
import '../../../core/widgets/large_amount_dialog.dart';
import '../../../core/widgets/past_month_dialog.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/l10n/l10n.dart';

/// Tarama Sonucu, "Fişi kontrol et" (ScanResult.dc.html): what the AI read,
/// for the user to check, fix and save. A correct scan saves with one tap.
class ScanResultScreen extends ConsumerStatefulWidget {
  const ScanResultScreen({super.key});

  @override
  ConsumerState<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends ConsumerState<ScanResultScreen> {
  /// Null when the screen was opened without a scan (it then goes back).
  ReceiptDraft? _draft;
  bool _saving = false;
  String? _saveError;

  /// The group picked for the "Ortak" items (see [_sharedGroup]).
  String? _groupId;

  /// Task 44: another member of [_groupId] who paid; null = I paid.
  String? _payerId;

  /// "Ortak kısım adı" (task 42): optional name of the Ortak part, shown
  /// in the Hesap defteri as "BİM (name)".
  final _sharedLabel = TextEditingController();

  /// The longest name receipts.shared_label takes (0022).
  static const _maxSharedLabel = 40;

  @override
  void dispose() {
    _sharedLabel.dispose();
    super.dispose();
  }

  /// My groups, or none while they load / after an error. (Read here; the
  /// build watches myGroupsProvider.)
  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  /// Where the "Ortak" items go: the picked group, or the only one. Null
  /// when no item is "Ortak" (and I paid) or no group is picked yet.
  GroupDetails? _sharedGroup(ReceiptDraft draft) =>
      draft.hasShared || _payerId != null
      ? chosenGroup(_groups, _groupId)
      : null;

  /// The payer's first name for the item toggle, or "Ben" when I paid.
  String _ownLabel() {
    final payer = _payerId;
    if (payer == null) return context.l10n.receiptMe;
    final name = chosenGroup(_groups, _groupId)?.memberOf(payer)?.displayName;
    return name == null ? context.l10n.ledgerPayer : name.split(' ').first;
  }

  /// "Ödeyen: …" tapped: pick the payer, which also picks the group.
  Future<void> _pickPayer() async {
    final me = ref.read(authProvider)?.id;
    if (me == null) return;
    final group = chosenGroup(_groups, _groupId);
    final picked = await showPayerPickerSheet(
      context,
      groups: _groups,
      me: me,
      selected: group == null
          ? null
          : (groupId: group.group.id, userId: _payerId ?? me),
    );
    if (!mounted || picked == null) return;
    final other = picked.userId == me ? null : picked.userId;
    final groupChanged = picked.groupId != group?.group.id;
    setState(() {
      final draft = _draft!;
      if (other != null && (other != _payerId || groupChanged)) {
        // Another payer: every item starts as Ortak.
        _draft = draft.allShared();
      } else if (groupChanged) {
        // The picked people belong to the old group.
        _draft = draft.clearPeople();
      }
      _payerId = other;
      _groupId = picked.groupId;
      _saveError = null;
    });
  }

  /// Why Kaydet can't save yet, or null.
  String? _blockReason(ReceiptDraft draft) {
    final reason = draft.blockReason;
    if (reason != null || _sharedGroup(draft) != null || !draft.hasShared) {
      return reason;
    }
    return _groups.isEmpty
        ? context.l10n.receiptGroupNeeded
        : context.l10n.receiptPickGroup;
  }

  @override
  void initState() {
    super.initState();
    final scan = ref.read(scanControllerProvider);
    if (scan is ScanFound) {
      _draft = ReceiptDraft.fromScan(scan.receipt);
    } else {
      // Opened directly (no scan), or brought back by Android after the app
      // was killed (task 49; Fiş tara below reopens the review): back to
      // Fiş tara, keeping the screens under it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.canPop() ? context.pop() : context.go(AppRoutes.scan);
      });
    }
  }

  void _update(ReceiptDraft draft) => setState(() {
    _draft = draft;
    _saveError = null;
  });

  Future<void> _editItem(ReceiptDraft draft, int index) async {
    final result = await showReceiptItemSheet(
      context,
      item: draft.items[index],
    );
    if (!mounted || result == null) return;
    final current = _draft!;
    _update(switch (result) {
      ItemSaved(:final item) => current.updateItem(index, item),
      ItemDeleted() => current.removeItem(index),
    });
  }

  Future<void> _addItem() async {
    final result = await showReceiptItemSheet(context);
    if (!mounted || result is! ItemSaved) return;
    _update(_draft!.addItem(result.item));
  }

  Future<void> _editInfo(ReceiptDraft draft) async {
    final info = await showReceiptInfoSheet(
      context,
      merchant: draft.merchant,
      date: draft.purchasedAt,
    );
    if (!mounted || info == null) return;
    var next = _draft!;
    if (info.merchant != next.merchant) next = next.withMerchant(info.merchant);
    final date = info.date;
    if (date != null && date != next.purchasedAt) next = next.withDate(date);
    if (!identical(next, _draft)) _update(next);
  }

  /// "Kişi…" on item [index]: pick who it is for. Only me → "Ben"; every
  /// member → "Ortak"; otherwise those people.
  Future<void> _pickPeople(int index) async {
    final me = ref.read(authProvider)?.id;
    final group = chosenGroup(_groups, _groupId);
    if (me == null) return;
    if (group == null) {
      // Several groups and none picked yet: make it Ortak so "Hangi grup?"
      // shows, and ask for the group first.
      _update(_draft!.setShared(index, true));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.receiptGroupFirst)));
      return;
    }
    final picked = await showMemberPickerSheet(
      context,
      group: group,
      me: me,
      initial: _draft!.items[index].sharedWith,
    );
    if (!mounted || picked == null) return;
    final draft = _draft!;
    _update(
      // Only the payer (me, or the member who paid) → their own item.
      picked.length == 1 && picked.single == (_payerId ?? me)
          ? draft.setShared(index, false)
          : picked.length == group.currentMembers.length
          ? draft.setShared(index, true)
          : draft.setPeople(index, picked),
    );
  }

  /// "Ortak" tapped while it can't be chosen (no group).
  void _explainShared() {
    final groups = ref.read(myGroupsProvider);
    final text = groups.isLoading
        ? context.l10n.groupsLoading
        : groups.hasError
        ? context.l10n.groupsLoadFailed
        : OwnerToggle.noGroupHint;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Leaving with edits asks first. The photo is deleted by Fiş tara once
  /// this screen is closed without saving.
  Future<bool> _confirmDiscard() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.scanUnsavedTitle),
        content: Text(dialogContext.l10n.scanUnsavedMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(dialogContext.l10n.scanLeave),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _save(ReceiptDraft draft) async {
    if (_saving) return;
    // Task 41: a receipt from a past month is counted there unless the
    // user says otherwise.
    DateTime? countedAt;
    final date = draft.purchasedAt;
    final now = ref.read(clockProvider)();
    if (date != null && isPastMonth(date, now)) {
      final choice = await showPastMonthDialog(
        context,
        noun: context.l10n.pastMonthNounReceipt,
        date: date,
        now: now,
      );
      if (!mounted || choice == null) return;
      switch (choice) {
        case PastMonthChoice.original:
          break;
        case PastMonthChoice.thisMonth:
          countedAt = now;
        case PastMonthChoice.change:
          // Kaydet asks again if the new date is still in a past month.
          await _editInfo(draft);
          return;
      }
    }
    if (!mounted) return;
    if (!await confirmLargeAmount(context, draft.paidKurus) || !mounted) {
      return;
    }
    final group = _sharedGroup(draft);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(scanControllerProvider.notifier)
          .save(
            draft,
            groupId: group?.group.id,
            countedAt: countedAt,
            sharedLabel: _sharedLabel.text,
            paidBy: _payerId,
          );
    } catch (error) {
      // Logged by the repository; the review stays so nothing is lost.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = switch (groupErrorCode(error)) {
          'not_a_member' => context.l10n.receiptNotMember,
          'payer_not_in_group' => context.l10n.receiptPayerNotMember,
          _ => saveErrorMessageFor(error),
        };
      });
      return;
    }
    if (!mounted) return;
    // The app-wide ScaffoldMessenger keeps the SnackBar visible on Home.
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final amount = group == null
        ? formatKurus(draft.paidKurus)
        : l10n.receiptYourShare(
            formatKurus(
              myReceiptShare(
                draft,
                group,
                ref.read(authProvider)?.id,
                payerId: _payerId,
              ),
            ),
          );
    context.go(AppRoutes.home);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.receiptSaved(draft.items.length, amount))),
      );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final scan = ref.watch(scanControllerProvider);
    // Rebuild when the groups load ("Ortak" is enabled with a group).
    ref.watch(myGroupsProvider);
    if (draft == null || scan is! ScanWithPhoto) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return PopScope(
      canPop: !draft.edited || scan is ScanSaved,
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
                      _ReceiptCard(
                        draft: draft,
                        today: ref.watch(todayProvider),
                        onTap: () => _editInfo(draft),
                      ),
                      if (_groups.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        PayerButton(
                          name: _payerId == null
                              ? context.l10n.commonYou
                              : _payerName(),
                          onTap: _pickPayer,
                        ),
                      ],
                      const SizedBox(height: _gap),
                      _CheckBanner(draft: draft),
                      SwitchDocumentButton(
                        label: context.l10n.scanSwitchToBill,
                        onTap: () => ref
                            .read(scanControllerProvider.notifier)
                            .switchToBill(draft.toReceipt()),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.l10n.receiptItemHeader,
                            style: AppTextStyles.label,
                          ),
                          Text(
                            context.l10n.commonWhoseIsIt,
                            style: AppTextStyles.label,
                          ),
                        ],
                      ),
                      const SizedBox(height: _gap),
                      _itemList(draft),
                      const SizedBox(height: _gap),
                      _summary(draft),
                      if (draft.hasShared || _payerId != null)
                        _groupSection(draft),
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
                  onPressed: _blockReason(draft) == null
                      ? () => _save(draft)
                      : null,
                  saving: _saving,
                  errorText: _saveError ?? _blockReason(draft),
                  label: draft.hasShared || _payerId != null
                      ? context.l10n.receiptSaveAndSplit
                      : context.l10n.commonSave,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The mockup's gap between blocks.
  static const double _gap = 16;

  Widget _header(ScanWithPhoto scan) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.chevron_left,
          semanticLabel: context.l10n.commonBack,
          // maybePop: PopScope asks first when there are edits.
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Text(
            context.l10n.receiptCheckTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        ScanPhotoThumbnail(
          photo: scan.photo,
          onTap: () => showReceiptPhoto(context, MemoryImage(scan.photo)),
        ),
      ],
    );
  }

  /// With a group: what each member pays for this receipt (task 38), me
  /// first. Without one (no shared items, or no group picked yet): "Benim
  /// payım / Ortak".
  Widget _summary(ReceiptDraft draft) {
    final group = _sharedGroup(draft);
    final me = ref.read(authProvider)?.id;
    if (group == null || me == null) return _SplitSummary(draft: draft);
    final members = group.currentMembers;
    final payer = _payerId ?? me;
    final totals = receiptPersonTotals(
      payer == me ? draft.items : itemsForPayer(draft.items, payer),
      discountKurus: draft.discountKurus,
      payerId: payer,
      memberIds: [for (final m in members) m.userId],
    );
    // Another payer: their row says so ("Mohammed (ödedi)").
    String label(String name, String id) =>
        id == _payerId ? context.l10n.receiptPayerPaid(name) : name;
    return PersonTotals(
      rows: [
        (context.l10n.commonYou, totals[me] ?? 0),
        for (final m in members)
          if (m.userId != me)
            (label(m.displayName, m.userId), totals[m.userId] ?? 0),
      ],
    );
  }

  /// The payer's full name ("Ödeyen" if they're no longer in the group).
  String _payerName() =>
      chosenGroup(_groups, _groupId)?.memberOf(_payerId)?.displayName ??
      context.l10n.ledgerPayer;

  /// The "Kişi…" chip of [item]: one person's first name ("Sen" for me),
  /// or "2 kişi". Null when the item isn't "Kişi…".
  String? _peopleLabel(ScannedItem item) {
    final people = item.sharedWith;
    if (people == null) return null;
    if (people.length != 1) {
      return context.l10n.receiptPeopleCount(people.length);
    }
    final id = people.single;
    if (id == ref.read(authProvider)?.id) return context.l10n.commonYou;
    final name = chosenGroup(_groups, _groupId)?.memberOf(id)?.displayName;
    return name == null
        ? context.l10n.receiptPeopleCount(1)
        : name.split(' ').first;
  }

  /// With "Ortak" items: "Hangi grup?" (two or more groups) and the line
  /// "Kuzeykent Evi · 3 kişi · toplam payın ₺…".
  Widget _groupSection(ReceiptDraft draft) {
    final groups = _groups;
    final group = _sharedGroup(draft);
    return Padding(
      padding: const EdgeInsets.only(top: _gap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Another payer fixes the group (picked with them).
          if (groups.length > 1 && _payerId == null) ...[
            GroupPicker(
              groups: groups,
              selected: group,
              onSelected: (id) => setState(() {
                // The picked people belong to the old group.
                if (id != _groupId) _draft = _draft!.clearPeople();
                _groupId = id;
                _saveError = null;
              }),
            ),
            const SizedBox(height: 8),
          ],
          if (group != null)
            Text(
              context.l10n.receiptGroupTotalShare(
                group.group.name,
                group.currentMembers.length,
                formatKurus(
                  myReceiptShare(
                    draft,
                    group,
                    ref.read(authProvider)?.id,
                    payerId: _payerId,
                  ),
                ),
              ),
              style: AppTextStyles.small,
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _sharedLabel,
            maxLength: _maxSharedLabel,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.receiptSharedLabel,
              hintText: context.l10n.receiptSharedLabelHint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemList(ReceiptDraft draft) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, item) in draft.items.indexed) ...[
            _ItemRow(
              item: item,
              onTap: () => _editItem(draft, i),
              // Without a group "Ortak" can't be chosen; an item that is
              // already "Ortak" (I left the group meanwhile) can go back.
              onSharedChanged: _groups.isEmpty && !item.shared
                  ? null
                  : (shared) => _update(_draft!.setShared(i, shared)),
              onPeople: () => _pickPeople(i),
              peopleLabel: _peopleLabel(item),
              onSharedDisabledTap: _explainShared,
              ownLabel: _ownLabel(),
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: CategoryChip.add(
                label: context.l10n.receiptAddItem,
                onTap: _addItem,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What this receipt costs me: the "Ben" part plus my share of the group
/// part: split equally in [group] (leftover kuruş to me as the payer, like
/// add_group_expense), or with "Kişi…" items by customReceiptShares.
/// [payerId]: another member paid (task 44); then it is my share only.
int myReceiptShare(
  ReceiptDraft draft,
  GroupDetails group,
  String? me, {
  String? payerId,
}) {
  if (me == null) return draft.split.mineKurus;
  final payer = payerId ?? me;
  return receiptPersonTotals(
        payer == me ? draft.items : itemsForPayer(draft.items, payer),
        discountKurus: draft.discountKurus,
        payerId: payer,
        memberIds: [for (final m in group.currentMembers) m.userId],
      )[me] ??
      0;
}

/// Badge · shop · date and item count · total. Tap to edit shop and date.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.draft,
    required this.today,
    required this.onTap,
  });

  final ReceiptDraft draft;

  /// Used when the date wasn't read (shown on the card).
  final DateTime today;
  final VoidCallback onTap;

  static const double _badgeSize = 48;
  static const double _editIconSize = 16;

  @override
  Widget build(BuildContext context) {
    final date = draft.purchasedAt;
    final count = context.l10n.receiptItemCount(draft.items.length);
    final badge = draft.badge;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              MerchantLogo(
                merchant: draft.merchant,
                badge: badge,
                size: _badgeSize,
                fallback: badge != null && badge.isNotEmpty
                    ? IconTile.text(
                        badge,
                        colors: CategoryColor.market,
                        size: _badgeSize,
                      )
                    : const IconTile.icon(
                        Icons.receipt_long_outlined,
                        colors: CategoryColor.market,
                        size: _badgeSize,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            draft.merchant,
                            style: AppTextStyles.sectionTitleSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.edit_outlined,
                          size: _editIconSize,
                          color: AppColors.textSecondary,
                          semanticLabel: context.l10n.receiptEditInfo,
                        ),
                      ],
                    ),
                    Text(
                      date == null
                          // Task 41: say which date is used instead.
                          ? context.l10n.receiptDateMissingLine(
                              formatDayMonth(today),
                              count,
                            )
                          : '${formatDate(date)} · $count',
                      style: AppTextStyles.labelRegular.copyWith(
                        color: date == null ? AppColors.warningText : null,
                      ),
                    ),
                    if (date != null && draft.yearCorrected)
                      Text(
                        context.l10n.receiptYearFixed,
                        style: AppTextStyles.labelRegular.copyWith(
                          color: AppColors.warningText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatKurus(
                  draft.totalMissing
                      ? draft.paidKurus
                      : draft.printedTotalKurus,
                ),
                style: AppTextStyles.headline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Green "AI read it" note, or a warning when the items don't add up to the
/// printed total (updates live as items change).
class _CheckBanner extends StatelessWidget {
  const _CheckBanner({required this.draft});

  final ReceiptDraft draft;

  static const double _iconSize = 18;

  @override
  Widget build(BuildContext context) {
    final mismatch = draft.mismatchMessage;
    final (text, icon, background, foreground) = switch (draft) {
      _ when draft.totalMissing => (
        context.l10n.receiptTotalMissing,
        Icons.warning_amber_rounded,
        AppColors.warningSoft,
        AppColors.warningTextStrong,
      ),
      _ when mismatch != null => (
        mismatch,
        Icons.warning_amber_rounded,
        AppColors.warningSoft,
        AppColors.warningTextStrong,
      ),
      _ => (
        context.l10n.receiptAiRead,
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

/// One item: "Süt 1L · ₺38,50", its category, Ben/Ortak. Rows the AI wasn't
/// sure about are highlighted until the user edits them.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.onTap,
    required this.onSharedChanged,
    required this.onPeople,
    required this.peopleLabel,
    required this.onSharedDisabledTap,
    required this.ownLabel,
  });

  final ScannedItem item;

  /// "Ben", or the payer's name (task 44).
  final String ownLabel;
  final VoidCallback onTap;
  final VoidCallback onPeople;
  final String? peopleLabel;

  /// Null: "Ortak" can't be chosen (no group).
  final ValueChanged<bool>? onSharedChanged;
  final VoidCallback onSharedDisabledTap;

  static String? _warningText(ScanWarning? warning) => switch (warning) {
    ScanWarning.priceMissing => currentL10n.receiptPriceMissing,
    ScanWarning.quantityMismatch => currentL10n.receiptQuantityMismatch,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final warning = _warningText(item.warning);
    return Material(
      color: warning == null ? AppColors.surface : AppColors.warningSoft,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.name} · ${formatKurus(item.totalKurus)}',
                      style: AppTextStyles.bodyStrong,
                    ),
                    const SizedBox(height: 4),
                    CategoryTag(item.category),
                    if (warning != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        warning,
                        style: AppTextStyles.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.warningText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              MiniOwnerToggle(
                shared: item.shared,
                peopleLabel: peopleLabel,
                onChanged: onSharedChanged,
                onPeople: onPeople,
                onDisabledTap: onSharedDisabledTap,
                ownLabel: ownLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Benim payım: ₺… · Ortak: ₺…".
class _SplitSummary extends StatelessWidget {
  const _SplitSummary({required this.draft});

  final ReceiptDraft draft;

  @override
  Widget build(BuildContext context) {
    final split = draft.split;
    final base = AppTextStyles.control.copyWith(
      fontWeight: FontWeight.w400,
      color: AppColors.textSecondary,
    );
    final strong = base.copyWith(
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    );
    TextSpan part(String label, int kurus) => TextSpan(
      text: '$label: ',
      style: base,
      children: [TextSpan(text: formatKurus(kurus), style: strong)],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Flexible: long amounts or a large font wrap instead of
          // overflowing.
          Flexible(
            child: Text.rich(
              part(context.l10n.receiptMyShare, split.mineKurus),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text.rich(
              part(context.l10n.historyFilterShared, split.sharedKurus),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
