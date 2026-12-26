import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/core/l10n/l10n.dart';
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
  // false: don't wait for everything to settle, e.g. to see a loading
  // spinner (which never settles).
  bool settle = true,
}) async {
  // Tests have no network; fall back to the default font.
  GoogleFonts.config.allowRuntimeFetching = false;

  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final fake = backend ?? FakeBackend(signedIn: signedIn);
  await tester.pumpWidget(
    ProviderScope(
      retry: FakeBackend.noRetry,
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
  if (skipSplash) {
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      // Enough frames for the redirect to Home and the page fade.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }
  return fake;
}

/// A bare MaterialApp for one widget, in Turkish like the app's tests
/// (task 51: the widgets read their texts from AppLocalizations).
MaterialApp testMaterialApp({required Widget home}) => MaterialApp(
  locale: const Locale('tr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);
