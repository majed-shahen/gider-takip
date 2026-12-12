import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/saved_switch.dart';
import '../../../core/widgets/settings_row.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/auth_error_messages.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../../budget/providers/budget_providers.dart';
import '../providers/profile_providers.dart';
import 'widgets/edit_income_sheet.dart';
import 'widgets/edit_name_sheet.dart';
import 'widgets/reset_buttons.dart';

/// Profil — docs/design/screens/Profile.dc.html
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  // Gap between the sections in the mockup.
  static const double _gap = 18;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingBottom,
          ),
          children: [
            _buildHeader(context),
            const SizedBox(height: _gap),
            const _UserCard(),
            const SizedBox(height: _gap),
            Text('Para', style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const _MoneyCard(),
            const SizedBox(height: _gap),
            Text('Otomatik takip', style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const _BankReadingCard(),
            const SizedBox(height: _gap),
            // Display only for now.
            const _RowsCard(
              children: [
                SettingsRow(title: 'Bildirimler', value: 'Açık'),
                SettingsRow(title: 'Dil', value: 'Türkçe', showDivider: false),
              ],
            ),
            const SizedBox(height: _gap),
            Text('Veriler', style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const ResetButtons(),
            const SizedBox(height: _gap),
            const _SignOutButton(),
          ],
        ),
      ),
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
            'Profil',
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

/// White card holding settings rows.
class _RowsCard extends StatelessWidget {
  const _RowsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(children: children),
      ),
    );
  }
}

class _UserCard extends ConsumerWidget {
  const _UserCard();

  static const double _avatarSize = 56;
  static const double _editButtonHeight = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authProvider)?.email ?? '';
    final name = ref.watch(displayNameProvider);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLarge),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            UserAvatar(name: name, size: _avatarSize, filled: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.profileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    email,
                    style: AppTextStyles.labelRegular,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => showEditNameSheet(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, _editButtonHeight),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                foregroundColor: AppColors.textPrimary,
                textStyle: AppTextStyles.label.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              child: const Text('Düzenle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoneyCard extends ConsumerWidget {
  const _MoneyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final income = ref.watch(monthlyIncomeProvider);
    // Null while loading or after an error: then no value is shown.
    final limitCount = ref.watch(budgetLimitsProvider).value?.length;

    return _RowsCard(
      children: [
        SettingsRow(
          title: 'Aylık gelir (maaş)',
          value: formatKurusCompact(income),
          valueStyle: AppTextStyles.bodyBold,
          onTap: () => showEditIncomeSheet(context),
        ),
        SettingsRow(
          title: 'Bütçe limitleri',
          value: switch (limitCount) {
            null => null,
            0 => 'Henüz yok',
            _ => '$limitCount kategori',
          },
          onTap: () => context.push(AppRoutes.budget),
        ),
        SettingsRow(
          title: 'Sabit giderler ve faturalar',
          onTap: () => context.push(AppRoutes.bills),
          showDivider: false,
        ),
      ],
    );
  }
}

class _BankReadingCard extends ConsumerWidget {
  const _BankReadingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(bankReadingEnabledProvider);
    final loaded = ref.watch(profileProvider).hasValue;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Banka mesajlarını oku',
                    style: AppTextStyles.bodyStrong,
                  ),
                ),
                SavedSwitch(
                  value: enabled,
                  enabled: loaded,
                  onSave: ref.read(profileProvider.notifier).setBankReading,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Sadece banka mesajları ve bildirimleri okunur. Mesajlar '
              'telefonunda işlenir, sunucuya gönderilmez. Yalnızca Android.',
              style: AppTextStyles.labelRegular.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignOutButton extends ConsumerWidget {
  const _SignOutButton();

  static const double _height = 50;

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Çıkış yapılsın mı?'),
        content: const Text('Tekrar giriş yaparak devam edebilirsin.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    // That's all: the data providers reset themselves (they watch
    // userSessionProvider) and the router guard opens Onboarding.
    try {
      await ref.read(authProvider.notifier).signOut();
    } on AuthFailure catch (failure) {
      // E.g. no internet: the session is kept, so the user stays signed in.
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(failure.kind))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton(
      onPressed: () => _confirmSignOut(context, ref),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(_height),
        foregroundColor: AppColors.dangerText,
        side: const BorderSide(color: AppColors.dangerBorder, width: 1.5),
        textStyle: AppTextStyles.bodyBold,
      ),
      child: const Text('Çıkış yap'),
    );
  }
}
