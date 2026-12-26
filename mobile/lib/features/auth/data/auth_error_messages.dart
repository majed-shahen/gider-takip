import '../../../core/l10n/l10n.dart';
import 'auth_repository.dart';

/// The message shown on Giriş / Kayıt / Profil when auth fails, in the
/// app's language.
String authErrorMessage(AuthFailureKind kind) {
  final l10n = currentL10n;
  return switch (kind) {
    AuthFailureKind.invalidCredentials => l10n.authErrorInvalidCredentials,
    AuthFailureKind.emailInUse => l10n.authErrorEmailInUse,
    AuthFailureKind.weakPassword => l10n.authErrorWeakPassword,
    AuthFailureKind.emailNotConfirmed => l10n.authErrorEmailNotConfirmed,
    AuthFailureKind.invalidCode => l10n.authErrorInvalidCode,
    AuthFailureKind.samePassword => l10n.authErrorSamePassword,
    AuthFailureKind.emailNotAuthorized => l10n.authErrorEmailNotAuthorized,
    AuthFailureKind.network => l10n.errorNetwork,
    AuthFailureKind.tooManyRequests => l10n.authErrorTooManyRequests,
    AuthFailureKind.unknown => l10n.authErrorUnknown,
  };
}
