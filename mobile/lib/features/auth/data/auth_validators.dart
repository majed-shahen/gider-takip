// Form validators for the auth screens. Each returns an error message in
// the app's language, or null when the value is valid.

import '../../../core/l10n/l10n.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

const minPasswordLength = 6;

String? validateName(String? value) {
  if (value == null || value.trim().isEmpty) {
    return currentL10n.validatorNameRequired;
  }
  return null;
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return currentL10n.validatorEmailRequired;
  if (!_emailPattern.hasMatch(email)) {
    return currentL10n.validatorEmailInvalid;
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return currentL10n.validatorPasswordRequired;
  }
  if (value.length < minPasswordLength) {
    return currentL10n.validatorPasswordTooShort(minPasswordLength);
  }
  return null;
}

/// Length of the code in the Supabase emails ("Email OTP Length").
const otpCodeLength = 6;

final _otpPattern = RegExp('^[0-9]{$otpCodeLength}\$');

String? validateOtpCode(String? value) {
  final code = value?.trim() ?? '';
  if (code.isEmpty) return currentL10n.validatorCodeRequired;
  if (!_otpPattern.hasMatch(code)) {
    return currentL10n.validatorCodeInvalid(otpCodeLength);
  }
  return null;
}

String? validatePasswordConfirm(String? value, String password) {
  if (value == null || value.isEmpty) return currentL10n.validatorPasswordAgain;
  if (value != password) return currentL10n.validatorPasswordsDontMatch;
  return null;
}
