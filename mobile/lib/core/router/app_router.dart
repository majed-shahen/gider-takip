import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/bills/presentation/bills_screen.dart';
import '../../features/budget/presentation/budget_screen.dart';
import '../../features/expenses/presentation/add_expense_screen.dart';
import '../../features/expenses/presentation/history_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'app_routes.dart';
import 'placeholder_screen.dart';

/// Screens you can open while signed out.
const _signedOutRoutes = {
  AppRoutes.onboarding,
  AppRoutes.login,
  AppRoutes.register,
};

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever the user signs in or out, without
  // rebuilding the router.
  final authChanges = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => authChanges.value++);
  ref.onDispose(authChanges.dispose);

  return GoRouter(
    initialLocation: AppRoutes.onboarding,
    refreshListenable: authChanges,
    redirect: (context, state) {
      final signedIn = ref.read(authProvider) != null;
      final onAuthScreen = _signedOutRoutes.contains(state.matchedLocation);

      if (!signedIn && !onAuthScreen) return AppRoutes.onboarding;
      if (signedIn && onAuthScreen) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),

      // The four tabs. indexedStack keeps each tab's state when switching.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => Scaffold(
          body: navigationShell,
          bottomNavigationBar: AppBottomNav(navigationShell: navigationShell),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.history,
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.groups,
                builder: (context, state) =>
                    const PlaceholderScreen(title: 'Ortak Ev'),
                routes: [
                  GoRoute(
                    path: ':groupId',
                    builder: (context, state) => PlaceholderScreen(
                      title: 'Grup ${state.pathParameters['groupId']}',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.report,
                builder: (context, state) =>
                    const PlaceholderScreen(title: 'Aylık Rapor'),
              ),
            ],
          ),
        ],
      ),

      // Full-screen pages without the bottom navigation bar.
      GoRoute(
        path: AppRoutes.addExpense,
        builder: (context, state) => const AddExpenseScreen(),
      ),
      GoRoute(
        path: AppRoutes.scan,
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Fiş Tarama'),
        routes: [
          GoRoute(
            path: 'result',
            builder: (context, state) =>
                const PlaceholderScreen(title: 'Tarama Sonucu'),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.bills,
        builder: (context, state) => const BillsScreen(),
      ),
      GoRoute(
        path: AppRoutes.budget,
        builder: (context, state) => const BudgetScreen(),
      ),
      GoRoute(
        path: AppRoutes.bankAlert,
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Banka Mesajı'),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );
});
