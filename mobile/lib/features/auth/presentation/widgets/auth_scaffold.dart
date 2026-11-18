import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_icon_button.dart';

/// Shared layout of Giriş and Kayıt: back button, title, subtitle, the form,
/// and a footer link pinned to the bottom (it scrolls on small screens).
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.body,
    required this.footer,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final Widget body;
  final Widget footer;

  static const double gap = 28;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.authPaddingH,
                AppSpacing.screenPaddingTop,
                AppSpacing.authPaddingH,
                AppSpacing.screenPaddingBottom,
              ),
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppIconButton(
                        icon: Icons.arrow_back,
                        semanticLabel: 'Geri',
                        onTap: onBack,
                      ),
                    ),
                    const SizedBox(height: gap),
                    Text(title, style: AppTextStyles.authTitle),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: gap),
                    body,
                    const SizedBox(height: gap),
                    const Spacer(),
                    footer,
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

/// Full-width primary button that shows a spinner while [loading].
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      // Stays enabled-looking while loading; taps are ignored.
      onPressed: loading ? () {} : onPressed,
      child: loading
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.surface,
              ),
            )
          : Text(label),
    );
  }
}

/// "Hesabın yok mu? **Kayıt ol**"
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Wrap so the link moves to a second line on narrow screens.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          question,
          style: AppTextStyles.control.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w400,
          ),
        ),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            textStyle: AppTextStyles.link.copyWith(fontWeight: FontWeight.w700),
          ),
          child: Text(action),
        ),
      ],
    );
  }
}

void showComingSoon(BuildContext context) =>
    showAuthMessage(context, 'Yakında');

/// Shows [message] (e.g. a Turkish auth error) at the bottom of the screen,
/// replacing any message that is still visible.
void showAuthMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
