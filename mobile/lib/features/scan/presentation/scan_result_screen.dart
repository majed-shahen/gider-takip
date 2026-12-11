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
import '../data/receipt_draft.dart';
import '../data/scanned_receipt.dart';
import '../providers/scan_providers.dart';
import 'widgets/category_tag.dart';
import 'widgets/mini_owner_toggle.dart';
import 'widgets/receipt_info_sheet.dart';
import 'widgets/receipt_item_sheet.dart';
import 'widgets/receipt_photo_viewer.dart';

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

  @override
  void initState() {
    super.initState();
    final scan = ref.read(scanControllerProvider);
    if (scan is ScanFound) {
      _draft = ReceiptDraft.fromScan(scan.receipt);
    } else {
      // Opened directly (no scan): back to Fiş tara.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.scan);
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

  void _explainShared() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text(OwnerToggle.comingSoonHint)),
      );
  }

  /// Leaving with edits asks first. The photo is deleted by Fiş tara once
  /// this screen is closed without saving.
  Future<bool> _confirmDiscard() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Değişiklikler kaydedilmedi'),
        content: const Text('Çıkarsan yaptığın düzeltmeler silinir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Çık'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _save(ReceiptDraft draft) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(scanControllerProvider.notifier).save(draft);
    } catch (error) {
      // Logged by the repository; the review stays so nothing is lost.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = saveErrorMessageFor(error);
      });
      return;
    }
    if (!mounted) return;
    // The app-wide ScaffoldMessenger keeps the SnackBar visible on Home.
    final messenger = ScaffoldMessenger.of(context);
    context.go(AppRoutes.home);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Fiş kaydedildi · ${draft.items.length} ürün · '
            '${formatKurus(draft.paidKurus)}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final scan = ref.watch(scanControllerProvider);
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
                      _ReceiptCard(draft: draft, onTap: () => _editInfo(draft)),
                      const SizedBox(height: _gap),
                      _CheckBanner(draft: draft),
                      const SizedBox(height: _gap),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Ürün', style: AppTextStyles.label),
                          Text('Kime ait?', style: AppTextStyles.label),
                        ],
                      ),
                      const SizedBox(height: _gap),
                      _itemList(draft),
                      const SizedBox(height: _gap),
                      _SplitSummary(draft: draft),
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
                  onPressed: draft.blockReason == null
                      ? () => _save(draft)
                      : null,
                  saving: _saving,
                  errorText: _saveError ?? draft.blockReason,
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
          semanticLabel: 'Geri',
          // maybePop: PopScope asks first when there are edits.
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Text(
            'Fişi kontrol et',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        _PhotoThumbnail(
          scan: scan,
          onTap: () => showReceiptPhoto(context, scan.photo),
        ),
      ],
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
              onSharedTap: _explainShared,
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: CategoryChip.add(label: 'Ürün ekle', onTap: _addItem),
            ),
          ),
        ],
      ),
    );
  }
}

/// The receipt photo, 44×44 in the header's right slot; tap to zoom.
class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({required this.scan, required this.onTap});

  final ScanWithPhoto scan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Fişin fotoğrafı',
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.iconTileRadius),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSpacing.minTouch,
            child: Image.memory(
              scan.photo,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              semanticLabel: 'Fişin fotoğrafı',
              errorBuilder: (context, error, stack) => const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge · shop · date and item count · total. Tap to edit shop and date.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.draft, required this.onTap});

  final ReceiptDraft draft;
  final VoidCallback onTap;

  static const double _badgeSize = 48;
  static const double _editIconSize = 16;

  @override
  Widget build(BuildContext context) {
    final date = draft.purchasedAt;
    final count = '${draft.items.length} ürün';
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
                        const Icon(
                          Icons.edit_outlined,
                          size: _editIconSize,
                          color: AppColors.textSecondary,
                          semanticLabel: 'Mağaza ve tarihi düzenle',
                        ),
                      ],
                    ),
                    Text(
                      date == null
                          ? 'Tarih okunamadı · $count'
                          : '${formatTrDate(date)} · $count',
                      style: AppTextStyles.labelRegular.copyWith(
                        color: date == null ? AppColors.warningText : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatKurus(
                  draft.totalMissing ? draft.paidKurus : draft.printedTotalKurus,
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
        'Fişteki toplam okunamadı. Ürünleri kontrol et.',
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
        'AI ürünleri okudu ve kategorilere ayırdı. Kontrol edip düzelt.',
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
    required this.onSharedTap,
  });

  final ScannedItem item;
  final VoidCallback onTap;
  final VoidCallback onSharedTap;

  static String? _warningText(ScanWarning? warning) => switch (warning) {
    ScanWarning.priceMissing => 'Fiyat okunamadı',
    ScanWarning.quantityMismatch => 'Miktar ile fiyat tutmuyor',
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
              MiniOwnerToggle(onSharedTap: onSharedTap),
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
          Flexible(child: Text.rich(part('Benim payım', split.mineKurus))),
          const SizedBox(width: 12),
          Flexible(
            child: Text.rich(
              part('Ortak', split.sharedKurus),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
