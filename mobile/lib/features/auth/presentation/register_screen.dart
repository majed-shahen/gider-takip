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
      // "Confirm email" is on in Supabase: no session until the link in the
      // email is clicked. Then the user signs in on Giriş.
      showAuthMessage(context, confirmEmailMessage);
      context.go(AppRoutes.login);
      return;
    }
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Hesap oluştur',
      subtitle: 'Harcamalarını takip etmeye birkaç adımda başla.',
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
                    label: 'Ad',
                    controller: _nameController,
                    hint: 'Adın',
                    validator: validateName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.givenName],
                  ),
                  const SizedBox(height: 16),
                  LabeledTextField(
                    label: 'E-posta',
                    controller: _emailController,
                    hint: 'ornek@mail.com',
                    validator: validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                  ),
                  const SizedBox(height: 16),
                  LabeledTextField(
                    label: 'Şifre',
                    controller: _passwordController,
                    hint: 'En az $minPasswordLength karakter',
                    validator: validatePassword,
                    isPassword: true,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  const SizedBox(height: 16),
                  LabeledTextField(
                    label: 'Şifre (tekrar)',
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
            label: 'Kayıt ol',
            loading: _submitting,
            onPressed: _submit,
          ),
        ],
      ),
      footer: AuthFooterLink(
        question: 'Zaten hesabın var mı?',
        action: 'Giriş yap',
        onTap: _back,
      ),
    );
  }
}
