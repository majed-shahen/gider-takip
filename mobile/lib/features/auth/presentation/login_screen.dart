import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../data/auth_error_messages.dart';
import '../data/auth_repository.dart';
import '../data/auth_validators.dart';
import '../providers/auth_provider.dart';
import 'widgets/auth_scaffold.dart';
import '../../../core/l10n/l10n.dart';

/// Giriş — docs/design/screens/Login.dc.html
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // Errors show only after the first submit, then update while typing.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  bool _submitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.onboarding);
    }
  }

  Future<void> _submit() async {
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await ref
          .read(authProvider.notifier)
          .signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on AuthFailure catch (failure) {
      if (failure.kind == AuthFailureKind.emailNotConfirmed) {
        return _openVerifyEmail();
      }
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthMessage(context, authErrorMessage(failure.kind));
      return;
    }
    if (!mounted) return;
    // go() replaces the whole stack, so Back cannot return to Giriş.
    context.go(AppRoutes.home);
  }

  /// The account exists but the email isn't confirmed: send a fresh code
  /// (the first one may have expired) and open E-postanı doğrula.
  Future<void> _openVerifyEmail() async {
    final email = _emailController.text.trim();
    try {
      await ref.read(authProvider.notifier).resendSignupCode(email);
    } on AuthFailure catch (failure) {
      // Too many requests = a code went out a moment ago; use that one.
      if (failure.kind != AuthFailureKind.tooManyRequests) {
        if (!mounted) return;
        setState(() => _submitting = false);
        showAuthMessage(context, authErrorMessage(failure.kind));
        return;
      }
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    context.push(AppRoutes.verifyEmailPath(email));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: context.l10n.authLoginTitle,
      subtitle: context.l10n.authLoginSubtitle,
      onBack: _back,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LabeledTextField(
                    label: context.l10n.commonEmail,
                    controller: _emailController,
                    hint: context.l10n.commonEmailHint,
                    validator: validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                  ),
                  const SizedBox(height: 16),
                  LabeledTextField(
                    label: context.l10n.commonPassword,
                    controller: _passwordController,
                    hint: '••••••••',
                    validator: validatePassword,
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push(
                AppRoutes.forgotPasswordPath(_emailController.text.trim()),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                textStyle: AppTextStyles.link,
              ),
              child: Text(context.l10n.authForgotPassword),
            ),
          ),
          const SizedBox(height: AuthScaffold.gap - 6),
          AuthSubmitButton(
            label: context.l10n.authSignIn,
            loading: _submitting,
            onPressed: _submit,
          ),
          const SizedBox(height: AuthScaffold.gap),
          const _OrDivider(),
          const SizedBox(height: AuthScaffold.gap),
          _GoogleButton(onPressed: () => showComingSoon(context)),
        ],
      ),
      footer: AuthFooterLink(
        question: context.l10n.authNoAccount,
        action: context.l10n.authSignUp,
        onTap: () => context.push(AppRoutes.register),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    const line = Expanded(child: Divider(color: AppColors.inputBorder));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(context.l10n.authOr, style: AppTextStyles.labelRegular),
        ),
        line,
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed});

  final VoidCallback onPressed;

  static const double _height = 52;
  static const double _markSize = 22;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(_height),
        foregroundColor: AppColors.textPrimary,
        textStyle: AppTextStyles.bodyStrong,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The mockup's circled "G" (no logo asset yet).
          Container(
            width: _markSize,
            height: _markSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.textPrimary, width: 2),
            ),
            child: Text(
              'G',
              style: AppTextStyles.small.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              context.l10n.authGoogle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
