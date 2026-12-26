import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/brandfetch_config.dart';
import 'core/config/supabase_config.dart';
import 'core/l10n/l10n.dart';
import 'core/l10n/language_store.dart';
import 'core/providers/today_provider.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/bank/background/bank_sms_background.dart';
import 'features/bank/providers/bank_providers.dart';
import 'features/notifications/providers/notification_providers.dart';
import 'features/profile/providers/language_provider.dart';
import 'features/splash/providers/splash_image_provider.dart';

/// A bank SMS that arrives while the app is closed (task 35): started by
/// BankSmsReceiver.kt in a headless engine, never by the app itself.
@pragma('vm:entry-point')
Future<void> bankSmsBackground(List<String> args) => runBankSmsBackground(args);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw behind the status and navigation bars, like the native splash, so
  // the Flutter splash's screen center is the display center.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Supabase URL + publishable key from mobile/.env (see .env.example).
  // initialize() also restores the stored session, so a signed-in user
  // starts signed in (authProvider reads it synchronously).
  await dotenv.load();
  final config = SupabaseConfig.fromEnv(dotenv.env);
  await Supabase.initialize(
    url: config.url,
    publishableKey: config.publishableKey,
  );

  // Decode the splash image before the first frame (the native splash is
  // still showing), so the Flutter splash can draw it immediately.
  final splashImage = await decodeSplashImage();

  // The language chosen on this phone (task 51), so the first frame is
  // already in it; null: follow the phone until the profile says otherwise.
  final savedLanguage = await const PrefsLanguageStore().read();

  runApp(
    ProviderScope(
      // No automatic retries of failed loads (Riverpod's default): the
      // screens show the error with "Tekrar dene" and the user decides.
      retry: (_, _) => null,
      overrides: [
        splashImageProvider.overrideWithValue(splashImage),
        savedLanguageProvider.overrideWithValue(savedLanguage),
        // Merchant logos; null (no logos, text badges only) if not in .env.
        brandfetchClientIdProvider.overrideWithValue(
          brandfetchClientIdFromEnv(dotenv.env),
        ),
      ],
      child: const App(),
    ),
  );
}

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Bank SMS are read while "Banka mesajlarını oku" is on (task 34).
    // listen, not watch: keeps it running without rebuilding the app.
    ref.listen(bankSyncProvider, (_, _) {});
    // Bill and rent reminders on the phone, and notification taps (task 35).
    ref.listen(reminderSyncProvider, (_, _) {});
    ref.listen(notificationTapProvider, (_, _) {});
    // "Onay bekleyen N kayıt var" on start and resume (task 44b).
    ref.listen(approvalNotifyProvider, (_, _) {});
    // "Today" moves on at midnight and on resume (Home, Bütçe, Rapor…).
    ref.listen(todayRefreshProvider, (_, _) {});
    // A tapped notification opens its screen on top of the current one.
    // On the splash it waits: the splash goes Home first, then opens it.
    ref.listen(pendingNotificationRouteProvider, (_, route) {
      if (route == null) return;
      final router = ref.read(routerProvider);
      final location = router.routeInformationProvider.value.uri.path;
      if (location == AppRoutes.splash) return;
      ref.read(pendingNotificationRouteProvider.notifier).take();
      if (ref.read(authProvider) == null) return;
      // Ortak Ev is a tab: switch to it instead of stacking a copy.
      route == AppRoutes.groups ? router.go(route) : router.push(route);
    });
    return MaterialApp.router(
      title: 'Payım', // the brand, the same in every language
      // Android may kill the app in the background (MIUI "camera boost"…).
      // With this, it comes back on the same screen with its saved state
      // (route stack, Gider Ekle draft, an open scan review), task 49.
      restorationScopeId: 'app',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // The app's language (task 51), also for the system widgets (date
      // picker, dialogs).
      locale: ref.watch(appLanguageProvider).locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
