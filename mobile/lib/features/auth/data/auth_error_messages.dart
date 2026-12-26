import 'auth_repository.dart';

/// Turkish message shown on Giriş / Kayıt / Profil when auth fails.
String authErrorMessage(AuthFailureKind kind) => switch (kind) {
  AuthFailureKind.invalidCredentials => 'E-posta veya şifre hatalı.',
  AuthFailureKind.emailInUse => 'Bu e-posta zaten kayıtlı. Giriş yapmayı dene.',
  AuthFailureKind.weakPassword =>
    'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seç.',
  AuthFailureKind.emailNotConfirmed => 'E-postanı henüz doğrulamadın.',
  AuthFailureKind.invalidCode =>
    'Kod hatalı ya da süresi dolmuş. Kontrol et veya yeni kod iste.',
  AuthFailureKind.samePassword => 'Yeni şifren eskisiyle aynı olamaz.',
  AuthFailureKind.emailNotAuthorized =>
    'Doğrulama e-postası gönderilemedi. Daha sonra tekrar dene.',
  AuthFailureKind.network =>
    'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.',
  AuthFailureKind.tooManyRequests =>
    'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.',
  AuthFailureKind.unknown => 'Bir şeyler ters gitti. Tekrar dene.',
};
