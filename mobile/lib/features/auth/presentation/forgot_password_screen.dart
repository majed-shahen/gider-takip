import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../data/auth_error_messages.dart';
import '../data/auth_repository.dart';
import '../data/auth_validators.dart';
import '../providers/auth_provider.dart';
import 'widgets/auth_scaffold.dart';
import '../../../core/l10n/l10n.dart';

enum _Step { email, code, password }

/// Şifremi unuttum (task 48): e-posta → 6-digit code → yeni şifre → Home.
/// One screen; the steps are local state, so Back goes one step back.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// What was typed on Giriş, if anything.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _Step _step = _Step.email;
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  bool _submitting = false;

  AuthNotifier get _auth => ref.read(authProvider.notifier);
  String get _email => _emailController.text.trim();

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _goTo(_Step step) => setState(() {
    _step = step;
    _autovalidate = AutovalidateMode.disabled;
  });

  /// Back: one step back; from the first step, back to Giriş.
  void _back() {
    switch (_step) {
      case _Step.email:
        _leave();
      case _Step.code:
        _codeController.clear();
        _goTo(_Step.email);
      case _Step.password:
        // The code is used up, so start over from the email.
        _auth.cancelRecovery();
        _codeController.clear();
        _goTo(_Step.email);
    }
  }

  void _leave() {
    _auth.cancelRecovery();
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
      switch (_step) {
        case _Step.email:
          await _auth.sendPasswordResetCode(_email);
        case _Step.code:
          await _auth.verifyRecoveryCode(
            email: _email,
            code: _codeController.text.trim(),
          );
        case _Step.password:
          await _auth.setNewPassword(_passwordController.text);
      }
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthMessage(context, authErrorMessage(failure.kind));
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    switch (_step) {
      case _Step.email:
        _goTo(_Step.code);
      case _Step.code:
        _goTo(_Step.password);
      case _Step.password:
        showAuthMessage(context, context.l10n.authPasswordUpdated);
        context.go(AppRoutes.home);
    }
  }

  Future<bool> _resend() async {
    try {
      await _auth.sendPasswordResetCode(_email);
    } on AuthFailure catch (failure) {
      if (mounted) showAuthMessage(context, authErrorMessage(failure.kind));
      return false;
    }
    if (mounted) showAuthMessage(context, context.l10n.authNewCodeSent);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, button) = switch (_step) {
      _Step.email => (
        context.l10n.authResetTitle,
        context.l10n.authResetSubtitle,
        context.l10n.authSendCode,
      ),
      _Step.code => (
        context.l10n.authEnterCodeTitle,
        context.l10n.authEnterCodeSubtitle(_email),
        context.l10n.authContinue,
      ),
      _Step.password => (
        context.l10n.authNewPasswordTitle,
        context.l10n.authNewPasswordSubtitle,
        context.l10n.authUpdatePassword,
      ),
    };

    // The system Back button behaves like the arrow: one step back.
    return PopScope(
      canPop: _step == _Step.email,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _auth.cancelRecovery();
        } else {
          _back();
        }
      },
      child: AuthScaffold(
        title: title,
        subtitle: subtitle,
        onBack: _back,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Form(
              key: _formKey,
              autovalidateMode: _autovalidate,
              child: _fields(),
            ),
            const SizedBox(height: AuthScaffold.gap),
            AuthSubmitButton(
              label: button,
              loading: _submitting,
              onPressed: _submit,
            ),
            if (_step == _Step.code) ...[
              const SizedBox(height: 8),
              ResendCodeButton(onResend: _resend),
            ],
          ],
        ),
        footer: AuthFooterLink(
          question: context.l10n.authRememberPassword,
          action: context.l10n.authSignIn,
          onTap: _leave,
        ),
      ),
    );
  }

  Widget _fields() => switch (_step) {
    _Step.email => LabeledTextField(
      label: context.l10n.commonEmail,
      controller: _emailController,
      hint: context.l10n.commonEmailHint,
      validator: validateEmail,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.email],
      onSubmitted: (_) => _submit(),
    ),
    _Step.code => AuthCodeField(
      controller: _codeController,
      onSubmitted: _submit,
    ),
    _Step.password => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledTextField(
          label: context.l10n.authNewPasswordTitle,
          controller: _passwordController,
          hint: context.l10n.authPasswordHint(minPasswordLength),
          validator: validatePassword,
          isPassword: true,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
        ),
        const SizedBox(height: 16),
        LabeledTextField(
          label: context.l10n.authNewPasswordAgain,
          controller: _confirmController,
          hint: '••••••••',
          validator: (value) =>
              validatePasswordConfirm(value, _passwordController.text),
          isPassword: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
      ],
    ),
  };
}
