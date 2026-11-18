import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Opens a modal bottom sheet the way every sheet in the app should look:
/// drag handle, full height allowed (scroll inside if needed), and content
/// kept clear of the system UI at the bottom.
///
/// Why: the app draws edge-to-edge (main.dart), so the Android navigation
/// bar (3-button or gesture) lies on top of the app. `useSafeArea` only
/// protects the top of a sheet, so without this the last button ended up
/// behind the navigation bar.
///
/// The content is lifted by whichever is taller:
///   * the keyboard (MediaQuery.viewInsets) while typing, or
///   * the navigation bar (MediaQuery.viewPadding) otherwise.
/// Not both: an open keyboard already covers the navigation bar area.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) =>
        AppBottomSheetInsets(child: builder(sheetContext)),
  );
}

/// The bottom padding used by [showAppBottomSheet]. Public for tests.
class AppBottomSheetInsets extends StatelessWidget {
  const AppBottomSheetInsets({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final systemBar = media.viewPadding.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: math.max(keyboard, systemBar)),
      // The space is handled here, so the content must not add it again
      // (e.g. a SafeArea or its own keyboard padding inside the sheet).
      child: MediaQuery(
        data: media
            .removeViewInsets(removeBottom: true)
            .removeViewPadding(removeBottom: true),
        child: child,
      ),
    );
  }
}
