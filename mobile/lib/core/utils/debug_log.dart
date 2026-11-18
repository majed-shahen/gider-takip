import 'package:flutter/foundation.dart';

/// Prints the original error (and stack) to the `flutter run` terminal, so
/// the real cause behind a Turkish message is visible while developing.
/// Does nothing in release builds (kDebugMode is false there).
void logError(String where, Object error, [StackTrace? stack]) {
  if (!kDebugMode) return;
  debugPrint('[$where] $error');
  if (stack != null) debugPrint(stack.toString());
}

/// Runs [action]; if it throws, logs the error with [logError] and rethrows
/// it unchanged. Used around every Supabase call in the repositories.
Future<T> logErrors<T>(String where, Future<T> Function() action) async {
  try {
    return await action();
  } catch (error, stack) {
    logError(where, error, stack);
    rethrow;
  }
}
