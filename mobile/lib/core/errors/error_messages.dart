import 'dart:async';
import 'dart:io';

/// Turkish messages for failed data loads / saves (expenses, bills...).
/// The original error is logged by the repositories (core/utils/debug_log.dart).

const networkErrorMessage =
    'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.';
const loadErrorMessage = 'Veriler yüklenemedi. Tekrar dene.';
const saveErrorMessage = 'Kaydedilemedi. Tekrar dene.';

/// Whether [error] means "no connection / no answer".
///
/// Supabase's database client reports a missing connection as the http
/// package's ClientException ("ClientException with SocketException: ...").
/// http is not a direct dependency of the app, so that one is recognised by
/// its text instead of its type.
bool isNetworkError(Object error) {
  if (error is SocketException || error is TimeoutException) return true;
  final text = error.toString();
  return text.contains('SocketException') ||
      text.startsWith('ClientException') ||
      text.contains('Failed host lookup') ||
      text.contains('Connection refused');
}

/// Message for a failed load.
String loadErrorMessageFor(Object error) =>
    isNetworkError(error) ? networkErrorMessage : loadErrorMessage;

/// Message for a failed save.
String saveErrorMessageFor(Object error) =>
    isNetworkError(error) ? networkErrorMessage : saveErrorMessage;
