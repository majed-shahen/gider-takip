import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../data/auth_error_messages.dart';
import '../data/auth_repository.dart';
import '../providers/auth_provider.dart';
import 'widgets/auth_scaffold.dart';
import '../../../core/l10n/l10n.dart';

/// E-postanı doğrula: the 6-digit code from the "Confirm signup" email
/// (task 48). Opened after Kayıt ol, and from Giriş when the email isn't
/// confirmed yet. There is no session until the code is right, so the app
/// can't be used before that.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  bool _submitting = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  Future<void> _submit() async {
    setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await ref
          .read(authProvider.notifier)
          .verifySignupCode(
            email: widget.email,
            code: _codeController.text.trim(),
          );
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthMessage(context, authErrorMessage(failure.kind));
      return;
    }
    if (!mounted) return;
    context.go(AppRoutes.home);
  }

  Future<bool> _resend() async {
    try {
      await ref.read(authProvider.notifier).resendSignupCode(widget.email);
    } on AuthFailure catch (failure) {
      if (mounted) showAuthMessage(context, authErrorMessage(failure.kind));
      return false;
    }
    if (mounted) showAuthMessage(context, context.l10n.authNewCodeSent);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: context.l10n.authVerifyTitle,
      subtitle: context.l10n.authVerifySubtitle(widget.email),
      onBack: _back,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: AuthCodeField(
              controller: _codeController,
              onSubmitted: _submit,
            ),
          ),
          const SizedBox(height: AuthScaffold.gap),
          AuthSubmitButton(
            label: context.l10n.authVerify,
            loading: _submitting,
            onPressed: _submit,
          ),
          const SizedBox(height: 8),
          ResendCodeButton(onResend: _resend),
        ],
      ),
      footer: AuthFooterLink(
        question: context.l10n.authDifferentEmail,
        action: context.l10n.authGoBack,
        onTap: _back,
      ),
    );
  }
}
