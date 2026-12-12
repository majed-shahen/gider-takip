import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/bank_duplicates.dart';
import '../data/bank_transaction.dart';
import '../data/sms_source.dart';
import '../providers/bank_providers.dart';
import 'widgets/bank_tx_card.dart';
import 'widgets/duplicate_sheet.dart';
import 'widgets/paste_sms_sheet.dart';
import 'widgets/save_bank_sheet.dart';

/// Banka harcamaları (task 34): the purchases found in bank SMS, waiting
/// for Kaydet or Yoksay. Nothing is saved without the user. The duplicate
/// sheet is docs/design/screens/BankAlert.dc.html; the list itself has no
/// mockup and uses the design system (cards like Faturalar).
class BankAlertScreen extends ConsumerStatefulWidget {
  const BankAlertScreen({super.key});

  @override
  ConsumerState<BankAlertScreen> createState() => _BankAlertScreenState();
}

class _BankAlertScreenState extends ConsumerState<BankAlertScreen> {
  /// Cards being saved / ignored (their buttons are disabled).
  final _busy = <String>{};

  BankTransactionsNotifier get _notifier =>
      ref.read(bankTransactionsProvider.notifier);

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(BankTransaction tx, Future<void> Function() action) async {
    setState(() => _busy.add(tx.id));
    try {
      await action();
    } on Object catch (error) {
      if (mounted) _snack(saveErrorMessageFor(error));
    } finally {
      if (mounted) setState(() => _busy.remove(tx.id));
    }
  }

  Future<void> _save(BankTransaction tx) async {
    final duplicate = findBankDuplicate(
      amountKurus: tx.amountKurus,
      occurredAt: tx.occurredAt,
      expenses: ref.read(loadedExpensesProvider),
    );
    if (duplicate != null) {
      final choice = await showDuplicateSheet(
        context,
        tx: tx,
        existing: duplicate,
      );
      if (!mounted || choice == null) return;
      if (choice == DuplicateChoice.merge) {
        await _run(tx, () async {
          await _notifier.merge(tx, duplicate);
          if (mounted) _snack('Birleştirildi · iki kez sayılmayacak.');
        });
        return;
      }
    }
    if (!mounted) return;
    final category = await showSaveBankSheet(context, tx);
    if (category != null && mounted) {
      _snack(
        'Harcama kaydedildi · ${category.label} · '
        '${formatKurusCompact(tx.amountKurus)}',
      );
    }
  }

  Future<void> _ignore(BankTransaction tx) => _run(tx, () async {
    await _notifier.ignore(tx);
    if (mounted) _snack('Yoksayıldı.');
  });

  Future<void> _paste() async {
    final result = await showPasteSmsSheet(context);
    if (result == PasteResult.added && mounted) _snack(result!.message);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bankTransactionsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _notifier.readInbox,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingTop,
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingBottom,
            ),
            children: [
              _buildHeader(context),
              const SizedBox(height: AppSpacing.sectionGap),
              const _ReadingInfo(),
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_outlined),
                label: const Text('SMS yapıştır'),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              AsyncStateView(
                values: [state],
                onRetry: () => ref.invalidate(bankTransactionsProvider),
                builder: (context) => _buildList(state.value ?? const []),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<BankTransaction> list) {
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: EmptyState(
          icon: Icons.sms_outlined,
          title: 'Yeni banka harcaması yok',
          message:
              'Banka SMS\'lerindeki harcamalar burada görünür; kaydetmeden '
              'önce sen onaylarsın.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, tx) in list.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          BankTxCard(
            tx: tx,
            busy: _busy.contains(tx.id),
            onSave: () => _save(tx),
            onIgnore: () => _ignore(tx),
          ),
        ],
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          semanticLabel: 'Geri',
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            'Banka harcamaları',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        // Same width as the back button so the title stays centered.
        const SizedBox(width: AppSpacing.minTouch),
      ],
    );
  }
}

/// Why SMS aren't read right now (nothing when they are).
class _ReadingInfo extends ConsumerWidget {
  const _ReadingInfo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(bankReadingEnabledProvider);
    final permission = ref.watch(smsPermissionProvider).value;
    final String? text = switch (permission) {
      null => null,
      SmsPermission.unsupported =>
        'Bu telefonda SMS okunamıyor. Banka mesajını "SMS yapıştır" ile '
            'ekleyebilirsin.',
      _ when !enabled =>
        'Banka mesajlarını okuma kapalı. Profil\'den açabilir ya da SMS '
            'yapıştırabilirsin.',
      SmsPermission.granted => null,
      _ =>
        'SMS izni yok. Profil\'den tekrar açabilir ya da SMS '
            'yapıştırabilirsin.',
    };
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, color: AppColors.primaryDark),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: AppTextStyles.control.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
