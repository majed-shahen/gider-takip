import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/brandfetch_config.dart';
import 'core/config/supabase_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/bank/providers/bank_providers.dart';
import 'features/splash/providers/splash_image_provider.dart';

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

  runApp(
    ProviderScope(
      // No automatic retries of failed loads (Riverpod's default): the
      // screens show the error with "Tekrar dene" and the user decides.
      retry: (_, _) => null,
      overrides: [
        splashImageProvider.overrideWithValue(splashImage),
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
    return MaterialApp.router(
      title: 'Payım',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Turkish system widgets (date picker, dialogs).
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
