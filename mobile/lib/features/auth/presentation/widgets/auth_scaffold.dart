import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../data/auth_validators.dart';
import '../../../../core/l10n/l10n.dart';

/// Shared layout of the auth screens (Giriş, Kayıt, E-postanı doğrula,
/// Şifremi unuttum): back button, title, subtitle, the form, and a footer
/// link pinned to the bottom (it scrolls on small screens).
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
                        semanticLabel: context.l10n.commonBack,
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

/// The 6-digit code field of E-postanı doğrula and Şifremi unuttum.
class AuthCodeField extends StatelessWidget {
  const AuthCodeField({
    super.key,
    required this.controller,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return LabeledTextField(
      label: context.l10n.authCodeLabel,
      controller: controller,
      hint: context.l10n.authCodeHint(otpCodeLength),
      validator: validateOtpCode,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(otpCodeLength),
      ],
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

/// "Kodu tekrar gönder", disabled with a countdown for [cooldown] after each
/// send (Supabase allows one email per user per 60 s). It starts counting
/// right away, because the screen opens just after a code was sent.
class ResendCodeButton extends StatefulWidget {
  const ResendCodeButton({
    super.key,
    required this.onResend,
    this.cooldown = const Duration(seconds: 60),
  });

  /// Sends a new code; returns whether it was sent (the caller shows errors).
  final Future<bool> Function() onResend;
  final Duration cooldown;

  @override
  State<ResendCodeButton> createState() => _ResendCodeButtonState();
}

class _ResendCodeButtonState extends State<ResendCodeButton> {
  Timer? _timer;
  int _secondsLeft = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _secondsLeft = widget.cooldown.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() => _sending = true);
    final sent = await widget.onResend();
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (sent) _startCooldown();
    });
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _secondsLeft > 0;
    // 59 → "0:59"
    final seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return Center(
      child: TextButton(
        onPressed: waiting || _sending ? null : _resend,
        style: TextButton.styleFrom(textStyle: AppTextStyles.link),
        child: Text(
          waiting
              ? context.l10n.authResendIn('${_secondsLeft ~/ 60}:$seconds')
              : context.l10n.authResendCode,
        ),
      ),
    );
  }
}

void showComingSoon(BuildContext context) =>
    showAuthMessage(context, context.l10n.commonComingSoon);

/// Shows [message] (e.g. a Turkish auth error) at the bottom of the screen,
/// replacing any message that is still visible.
void showAuthMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
