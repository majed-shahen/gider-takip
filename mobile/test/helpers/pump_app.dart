import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/features/auth/data/app_user.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/router/app_routes.dart';
import 'package:mobile/main.dart';

const testUser = AppUser(email: 'majed@example.com', displayName: 'Majed');

/// Starts as [testUser] instead of signed out.
class _SignedInAuth extends AuthNotifier {
  @override
  AppUser? build() => testUser;
}

/// Pumps the whole app on a phone-sized (390×844) screen.
///
/// The splash is skipped unless [skipSplash] is false. With [signedIn] (the default) the auth guard sends
/// the app straight to Home; otherwise it starts on Onboarding.
Future<void> pumpApp(
  WidgetTester tester, {
  bool signedIn = true,
  bool skipSplash = true,
}) async {
  // Tests have no network; fall back to the default font.
  GoogleFonts.config.allowRuntimeFetching = false;

  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // Skip the splash; the guard then sends signed-in users to Home.
        if (skipSplash)
          initialLocationProvider.overrideWithValue(AppRoutes.onboarding),
        if (signedIn) authProvider.overrideWith(_SignedInAuth.new),
      ],
      child: const App(),
    ),
  );
  // The splash runs on a timer; its tests advance time themselves.
  if (skipSplash) await tester.pumpAndSettle();
}
