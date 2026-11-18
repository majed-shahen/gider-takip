import 'auth_repository.dart';

/// Turkish message shown on Giriş / Kayıt / Profil when auth fails.
String authErrorMessage(AuthFailureKind kind) => switch (kind) {
  AuthFailureKind.invalidCredentials => 'E-posta veya şifre hatalı.',
  AuthFailureKind.emailInUse => 'Bu e-posta zaten kayıtlı. Giriş yapmayı dene.',
  AuthFailureKind.weakPassword =>
    'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seç.',
  AuthFailureKind.emailNotConfirmed =>
    'E-postanı henüz doğrulamadın. Gelen kutundaki bağlantıya tıkla.',
  AuthFailureKind.network =>
    'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.',
  AuthFailureKind.tooManyRequests =>
    'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.',
  AuthFailureKind.unknown => 'Bir şeyler ters gitti. Tekrar dene.',
};

/// Shown after sign-up when "Confirm email" is on in Supabase.
const confirmEmailMessage =
    'Hesabın oluşturuldu. E-postana gelen bağlantıya tıkla, sonra giriş yap.';
