import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/expenses/presentation/add_expense_screen.dart';
import '../../features/expenses/presentation/history_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'app_routes.dart';
import 'placeholder_screen.dart';

/// Exposed as a provider so auth redirects can read other providers later.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    // TODO: switch to AppRoutes.onboarding once auth is added.
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Karşılama'),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const PlaceholderScreen(title: 'Giriş'),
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
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Faturalar'),
      ),
      GoRoute(
        path: AppRoutes.budget,
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Bütçe Limitleri'),
      ),
      GoRoute(
        path: AppRoutes.bankAlert,
        builder: (context, state) =>
            const PlaceholderScreen(title: 'Banka Mesajı'),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const PlaceholderScreen(title: 'Profil'),
      ),
    ],
  );
});
