import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/bank/presentation/bank_alert_screen.dart';
import '../../features/bills/presentation/bills_screen.dart';
import '../../features/budget/presentation/budget_screen.dart';
import '../../features/categories/presentation/categories_screen.dart';
import '../../features/expenses/presentation/add_expense_screen.dart';
import '../../features/expenses/presentation/history_screen.dart';
import '../../features/groups/presentation/group_detail_screen.dart';
import '../../features/groups/presentation/ledger_screen.dart';
import '../../features/groups/presentation/groups_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/report/presentation/report_screen.dart';
import '../../features/scan/presentation/scan_review_screen.dart';
import '../../features/scan/presentation/receipt_detail_screen.dart';
import '../../features/scan/presentation/scan_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/groups/providers/groups_providers.dart';
import '../widgets/app_bottom_nav.dart';
import 'app_routes.dart';

/// Screens you can open while signed out.
const _signedOutRoutes = {
  AppRoutes.onboarding,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.verifyEmail,
  AppRoutes.forgotPassword,
};

/// Fades the page in instead of the platform slide, e.g. splash → Onboarding
/// or Home (also used for sign-in → Home and sign-out → Onboarding).
CustomTransitionPage<void> fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // Like go_router's own pages, so the page comes back after the app was
    // killed in the background (task 49).
    restorationId: state.pageKey.value,
    child: child,
    transitionDuration: const Duration(milliseconds: 400),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Where the app starts. Tests override it to skip the splash.
final initialLocationProvider = Provider<String>((ref) => AppRoutes.splash);

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever the user signs in or out, without
  // rebuilding the router.
  final authChanges = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => authChanges.value++);
  ref.onDispose(authChanges.dispose);

  return GoRouter(
    initialLocation: ref.read(initialLocationProvider),
    // The route stack (also pushed screens) is saved by Android and comes
    // back after the app was killed in the background (task 49).
    restorationScopeId: 'router',
    refreshListenable: authChanges,
    redirect: (context, state) {
      // The splash is open to everyone; it decides where to go next.
      if (state.matchedLocation == AppRoutes.splash) return null;

      final signedIn = ref.read(authProvider) != null;
      final onAuthScreen = _signedOutRoutes.contains(state.matchedLocation);

      if (!signedIn && !onAuthScreen) return AppRoutes.onboarding;
      if (signedIn && onAuthScreen) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        pageBuilder: (context, state) =>
            fadePage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) =>
            VerifyEmailScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => ForgotPasswordScreen(
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),

      // The four tabs. indexedStack keeps each tab's state when switching.
      StatefulShellRoute.indexedStack(
        restorationScopeId: 'tabs',
        pageBuilder: (context, state, navigationShell) => fadePage(
          state,
          Scaffold(
            body: navigationShell,
            // The badge: entries waiting for my approval (task 44b).
            bottomNavigationBar: Consumer(
              builder: (context, ref, _) => AppBottomNav(
                navigationShell: navigationShell,
                groupsBadge: ref.watch(pendingApprovalCountProvider),
              ),
            ),
          ),
        ),
        branches: [
          StatefulShellBranch(
            restorationScopeId: 'tab-home',
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            restorationScopeId: 'tab-history',
            routes: [
              GoRoute(
                path: AppRoutes.history,
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            restorationScopeId: 'tab-groups',
            routes: [
              GoRoute(
                path: AppRoutes.groups,
                builder: (context, state) => GroupsScreen(
                  highlightApproval: state.uri.queryParameters['approval'],
                ),
                routes: [
                  GoRoute(
                    path: ':groupId',
                    builder: (context, state) => GroupDetailScreen(
                      groupId: state.pathParameters['groupId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'ledger/:userId',
                        builder: (context, state) => LedgerScreen(
                          groupId: state.pathParameters['groupId']!,
                          otherId: state.pathParameters['userId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            restorationScopeId: 'tab-report',
            routes: [
              GoRoute(
                path: AppRoutes.report,
                builder: (context, state) => const ReportScreen(),
              ),
            ],
          ),
        ],
      ),

      // Full-screen pages without the bottom navigation bar.
      GoRoute(
        path: AppRoutes.addExpense,
        builder: (context, state) =>
            AddExpenseScreen(groupId: state.uri.queryParameters['group']),
      ),
      GoRoute(
        path: AppRoutes.editExpense,
        builder: (context, state) =>
            AddExpenseScreen(editExpenseId: state.pathParameters['expenseId']),
      ),
      GoRoute(
        path: AppRoutes.scan,
        builder: (context, state) => const ScanScreen(),
        routes: [
          GoRoute(
            path: 'result',
            // Tarama Sonucu or Faturayı kontrol et (task 32).
            builder: (context, state) => const ScanReviewScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.receiptDetail,
        builder: (context, state) => ReceiptDetailScreen(
          receiptId: state.pathParameters['receiptId']!,
          expenseId: state.uri.queryParameters['expense'],
        ),
      ),
      GoRoute(
        path: AppRoutes.bills,
        builder: (context, state) => BillsScreen(
          payBillId: state.uri.queryParameters['pay'],
          showRecurring: state.uri.queryParameters['section'] == 'recurring',
        ),
      ),
      GoRoute(
        path: AppRoutes.budget,
        builder: (context, state) =>
            BudgetScreen(highlightLimitId: state.uri.queryParameters['limit']),
      ),
      GoRoute(
        path: AppRoutes.bankAlert,
        builder: (context, state) => const BankAlertScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.categories,
        builder: (context, state) => const CategoriesScreen(),
      ),
    ],
  );
});
