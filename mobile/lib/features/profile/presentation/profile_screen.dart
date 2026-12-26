import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/saved_switch.dart';
import '../../../core/widgets/settings_row.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/auth_error_messages.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bank/data/sms_source.dart';
import '../../bank/providers/bank_providers.dart';
import '../../budget/providers/budget_providers.dart';
import '../../notifications/data/local_notifications.dart';
import '../../notifications/presentation/notification_permission_flow.dart';
import '../../notifications/presentation/reminder_settings_sheet.dart';
import '../../notifications/providers/notification_providers.dart';
import '../providers/language_provider.dart';
import '../providers/profile_providers.dart';
import 'widgets/edit_income_sheet.dart';
import 'widgets/edit_name_sheet.dart';
import 'widgets/language_sheet.dart';
import 'widgets/reset_buttons.dart';
import '../../../core/l10n/l10n.dart';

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
            Text(context.l10n.profileMoney, style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const _MoneyCard(),
            const SizedBox(height: _gap),
            Text(context.l10n.profileAutoTracking, style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const _BankReadingCard(),
            const SizedBox(height: _gap),
            Text(context.l10n.profileNotifications, style: AppTextStyles.label),
            const SizedBox(height: _gap),
            const _NotificationsCard(),
            const SizedBox(height: _gap),
            const _LanguageCard(),
            const SizedBox(height: _gap),
            Text(context.l10n.profileData, style: AppTextStyles.label),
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
          semanticLabel: context.l10n.commonBack,
          onTap: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        Expanded(
          child: Text(
            context.l10n.profileTitle,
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
              child: Text(context.l10n.commonEdit),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Dil" (task 51): the current language; tapping opens the choice.
class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    return _RowsCard(
      children: [
        SettingsRow(
          title: context.l10n.profileLanguage,
          value: languageName(context, language),
          showDivider: false,
          onTap: () => showLanguageSheet(context),
        ),
      ],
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
          title: context.l10n.profileIncome,
          value: formatKurusCompact(income),
          valueStyle: AppTextStyles.bodyBold,
          onTap: () => showEditIncomeSheet(context),
        ),
        SettingsRow(
          title: context.l10n.profileBudgetLimits,
          value: switch (limitCount) {
            null => null,
            0 => context.l10n.profileNoLimits,
            final count => context.l10n.profileLimitCount(count),
          },
          onTap: () => context.push(AppRoutes.budget),
        ),
        SettingsRow(
          title: context.l10n.profileCategories,
          onTap: () => context.push(AppRoutes.categories),
        ),
        SettingsRow(
          title: context.l10n.profileRecurringAndBills,
          onTap: () => context.push(AppRoutes.bills),
          showDivider: false,
        ),
      ],
    );
  }
}

/// "Banka mesajlarını oku" (task 34). Turning it on explains what is read
/// and kept, then asks Android for the SMS permission. Declined: the switch
/// stays off and "SMS yapıştır" still works.
Future<bool?> setBankReading(
  BuildContext context,
  WidgetRef ref,
  bool on,
) async {
  final profile = ref.read(profileProvider.notifier);
  if (!on) return profile.setBankReading(false);

  void snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  // Fresh: it may have changed in Android settings since the app started.
  ref.invalidate(smsPermissionProvider);
  var permission = await ref.read(smsPermissionProvider.future);
  if (!context.mounted) return null;
  switch (permission) {
    case SmsPermission.granted:
      break;
    case SmsPermission.unsupported:
      snack(context.l10n.profileBankSmsAndroidOnly);
      return null;
    case SmsPermission.permanentlyDenied:
      final open = await showConfirmDialog(
        context,
        title: context.l10n.profileSmsPermissionOffTitle,
        message: context.l10n.profileSmsPermissionOffMessage,
        action: context.l10n.commonOpenSettings,
      );
      if (open) await ref.read(smsSourceProvider).openSettings();
      return null;
    case SmsPermission.denied:
      final agreed = await showConfirmDialog(
        context,
        title: context.l10n.profileReadBankSms,
        message: bankPermissionExplanation,
        action: context.l10n.commonAllow,
      );
      if (!agreed) return null;
      permission = await ref.read(smsPermissionProvider.notifier).request();
      if (!context.mounted) return null;
      if (permission != SmsPermission.granted) {
        snack(bankPermissionDeniedMessage);
        return null;
      }
  }
  final saved = await profile.setBankReading(true);
  // Task 35: a bank SMS that arrives while the app is closed shows a
  // notification. Declined: reading still works when the app is opened.
  // Task 40: then the background permissions, so it can notify on time.
  if (saved && context.mounted) {
    final allowed = await ensureNotificationPermission(
      context,
      ref,
      deniedMessage: bankNotificationsDeniedMessage,
    );
    if (allowed && context.mounted) await ensureBackgroundWork(context, ref);
  }
  return saved;
}

/// Shown before Android's permission dialog.
String get bankPermissionExplanation =>
    currentL10n.profileBankPermissionExplanation;

String get bankPermissionDeniedMessage =>
    currentL10n.profileBankPermissionDenied;

class _BankReadingCard extends ConsumerWidget {
  const _BankReadingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(bankReadingEnabledProvider);
    final loaded = ref.watch(profileProvider).hasValue;
    final pending = ref.watch(pendingBankCountProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The "nosms" build can't read SMS: only "Banka harcamaları"
            // (with "SMS yapıştır") stays.
            if (smsReadingBuild) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.profileReadBankSms,
                      style: AppTextStyles.bodyStrong,
                    ),
                  ),
                  SavedSwitch(
                    value: enabled,
                    enabled: loaded,
                    onSave: (on) => setBankReading(context, ref, on),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                context.l10n.profileBankReadingInfo,
                style: AppTextStyles.labelRegular.copyWith(height: 1.45),
              ),
              const SizedBox(height: 4),
            ],
            SettingsRow(
              title: context.l10n.profileBankExpenses,
              value: pending > 0
                  ? context.l10n.profileBankPending(pending)
                  : null,
              showDivider: false,
              onTap: () => context.push(AppRoutes.bankAlert),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Bildirimler" (tasks 35 and 40): the "Son ödeme günü hatırlat" switch
/// (the same setting as on Faturalar), "Hatırlatma ayarları" with a summary,
/// and a line when Android's notifications are off.
class _NotificationsCard extends ConsumerWidget {
  const _NotificationsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(billRemindersProvider);
    final loaded = ref.watch(profileProvider).hasValue;
    final settings = ref.watch(reminderSettingsProvider);
    final permission = ref.watch(notificationPermissionProvider).value;
    final blocked =
        permission == NotificationPermission.denied ||
        permission == NotificationPermission.permanentlyDenied;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.profileBillReminders,
                        style: AppTextStyles.bodyStrong,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.profileBillRemindersInfo,
                        style: AppTextStyles.labelRegular,
                      ),
                    ],
                  ),
                ),
                SavedSwitch(
                  value: enabled,
                  enabled: loaded,
                  onSave: (on) => setBillReminders(context, ref, on),
                ),
              ],
            ),
            if (enabled && blocked)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.profilePhoneNotificationsOff,
                      style: AppTextStyles.labelRegular.copyWith(
                        color: AppColors.warningText,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ensureNotificationPermission(
                      context,
                      ref,
                      deniedMessage: remindersDeniedMessage,
                    ),
                    child: Text(context.l10n.commonAllow),
                  ),
                ],
              ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: AppColors.divider),
            InkWell(
              onTap: loaded ? () => showReminderSettingsSheet(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.profileReminderSettings,
                            style: AppTextStyles.bodyStrong,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            settings.summary,
                            style: AppTextStyles.labelRegular,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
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
        title: Text(dialogContext.l10n.profileSignOutQuestion),
        content: Text(dialogContext.l10n.profileSignOutMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(dialogContext.l10n.profileSignOut),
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
      child: Text(context.l10n.profileSignOut),
    );
  }
}
