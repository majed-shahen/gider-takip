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
    return 'Geçerli bir e-posta adresi girin';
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

String? validatePasswordConfirm(String? value, String password) {
  if (value == null || value.isEmpty) return 'Şifreyi tekrar girin';
  if (value != password) return 'Şifreler eşleşmiyor';
  return null;
}
