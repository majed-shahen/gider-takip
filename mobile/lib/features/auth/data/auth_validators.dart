// Form validators for the auth screens. Each returns a Turkish error
// message, or null when the value is valid.

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

const minPasswordLength = 6;

String? validateName(String? value) {
  if (value == null || value.trim().isEmpty) return 'Ad gerekli';
  return null;
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'E-posta gerekli';
  if (!_emailPattern.hasMatch(email)) {
    return 'Geçerli bir e-posta adresi gir';
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Şifre gerekli';
  if (value.length < minPasswordLength) {
    return 'Şifre en az $minPasswordLength karakter olmalı';
  }
  return null;
}

/// Length of the code in the Supabase emails ("Email OTP Length").
const otpCodeLength = 6;

final _otpPattern = RegExp('^[0-9]{$otpCodeLength}\$');

String? validateOtpCode(String? value) {
  final code = value?.trim() ?? '';
  if (code.isEmpty) return 'Kod gerekli';
  if (!_otpPattern.hasMatch(code)) return '$otpCodeLength haneli kodu gir';
  return null;
}

String? validatePasswordConfirm(String? value, String password) {
  if (value == null || value.isEmpty) return 'Şifreyi tekrar gir';
  if (value != password) return 'Şifreler eşleşmiyor';
  return null;
}
