import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/router/app_routes.dart';
import 'package:mobile/main.dart';

import 'fake_backend.dart';

/// Pumps the whole app on a phone-sized (390×844) screen, on an offline
/// [FakeBackend] (returned, so tests can make calls fail or inspect data).
///
/// The splash is skipped unless [skipSplash] is false. With [signedIn] (the
/// default) the test user's session is "restored" and the guard sends the
/// app straight to Home; otherwise it starts on Onboarding.
Future<FakeBackend> pumpApp(
  WidgetTester tester, {
  bool signedIn = true,
  bool skipSplash = true,
  FakeBackend? backend,
}) async {
  // Tests have no network; fall back to the default font.
  GoogleFonts.config.allowRuntimeFetching = false;

  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final fake = backend ?? FakeBackend(signedIn: signedIn);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // Skip the splash; the guard then sends signed-in users to Home.
        if (skipSplash)
          initialLocationProvider.overrideWithValue(AppRoutes.onboarding),
        ...fake.overrides,
      ],
      child: const App(),
    ),
  );
  // The splash runs on a timer; its tests advance time themselves.
  if (skipSplash) await tester.pumpAndSettle();
  return fake;
}
