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

/// Kayıt ol. There is no mockup; it follows the Giriş layout.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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
    final SignUpResult result;
    try {
      result = await ref
          .read(authProvider.notifier)
          .signUp(
            name: _nameController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthMessage(context, authErrorMessage(failure.kind));
      return;
    }
    if (!mounted) return;
    if (result.needsEmailConfirmation) {
      // "Confirm email" is on in Supabase: no session until the 6-digit
      // code from the email is entered. Back from there goes to Giriş.
      context.go(AppRoutes.verifyEmailPath(_emailController.text.trim()));
      return;
    }
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: context.l10n.authRegisterTitle,
      subtitle: context.l10n.authRegisterSubtitle,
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
                    label: context.l10n.commonName,
                    controller: _nameController,
                    hint: context.l10n.authNameHint,
                    validator: validateName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.givenName],
                  ),
                  const SizedBox(height: 16),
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
                    hint: context.l10n.authPasswordHint(minPasswordLength),
                    validator: validatePassword,
                    isPassword: true,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  const SizedBox(height: 16),
                  LabeledTextField(
                    label: context.l10n.authPasswordAgain,
                    controller: _confirmController,
                    hint: '••••••••',
                    validator: (value) => validatePasswordConfirm(
                      value,
                      _passwordController.text,
                    ),
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AuthScaffold.gap),
          AuthSubmitButton(
            label: context.l10n.authSignUp,
            loading: _submitting,
            onPressed: _submit,
          ),
        ],
      ),
      footer: AuthFooterLink(
        question: context.l10n.authHaveAccount,
        action: context.l10n.authSignIn,
        onTap: _back,
      ),
    );
  }
}
