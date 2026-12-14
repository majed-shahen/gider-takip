import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// How long a SnackBar with an action ("Geri al") stays.
const actionSnackBarDuration = Duration(seconds: 5);

/// Shows [message] with an action ([actionLabel] → [onAction]), the same on
/// every screen:
/// - it disappears after [actionSnackBarDuration] (Flutter otherwise keeps
///   action SnackBars until they're dismissed: persist),
/// - it has a small ✕,
/// - it closes when the user goes to another screen ([router]).
///
/// [messenger] and [router] are taken by the caller before any await, since
/// the sheet or screen that started it may be gone by then.
void showActionSnackBar({
  required ScaffoldMessengerState messenger,
  required GoRouter? router,
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
}) {
  messenger.hideCurrentSnackBar();
  final controller = messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: actionSnackBarDuration,
      persist: false,
      showCloseIcon: true,
      action: SnackBarAction(label: actionLabel, onPressed: onAction),
    ),
  );
  if (router == null) return;

  final delegate = router.routerDelegate;
  // The whole page stack: a pushed page (Faturalar over Ana Sayfa) can
  // leave the uri unchanged, the stack never.
  var done = false;
  Object? shownOn;
  void onRouteChange() {
    if (done || delegate.currentConfiguration == shownOn) return;
    done = true;
    delegate.removeListener(onRouteChange);
    controller.close();
  }

  // Watched from the next frame: a caller may leave the screen right after
  // showing it (Sil on a receipt goes back to the list), and the SnackBar
  // belongs to the screen it then appears on.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (done) return;
    shownOn = delegate.currentConfiguration;
    delegate.addListener(onRouteChange);
  });
  controller.closed.whenComplete(() {
    done = true;
    delegate.removeListener(onRouteChange);
  });
}
