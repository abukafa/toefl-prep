import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/admin_dashboard_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/cohort/cohort_screen.dart';
import '../../features/cohort/streak_celebration_screen.dart';
import '../../features/drills/drill_runner_screen.dart';
import '../../features/drills/drills_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/lab_sync/lab_sync_screen.dart';
import '../../features/speak/speak_screen.dart';
import '../providers/app_providers.dart';
import '../theme/app_tokens.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRefresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, __) {
    authRefresh.value++;
  });
  ref.onDispose(authRefresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: authRefresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final hasAccess = auth.hasAccess;
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      if (!hasAccess && !isAuthRoute) {
        return '/login';
      }
      if (hasAccess && isAuthRoute) {
        return auth.isStaff ? '/admin/overview' : '/home';
      }
      if (hasAccess && auth.isStaff && state.matchedLocation == '/home') {
        return '/admin/overview';
      }
      if (hasAccess &&
          !auth.isStaff &&
          state.matchedLocation.startsWith('/admin')) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/admin',
        redirect: (context, state) => '/admin/overview',
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdminShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/overview',
                builder: (context, state) => const AdminOverviewPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/questions',
                builder: (context, state) => const AdminQuestionsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/drills',
                builder: (context, state) => const AdminDrillsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/mock-lab',
                builder: (context, state) => const AdminMockLabPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/reports',
                builder: (context, state) => const AdminReportsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/users',
                builder: (context, state) => const AdminUsersView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/cohorts',
                builder: (context, state) => const AdminCohortsView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/bands',
                builder: (context, state) => const AdminBandConfigView(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/drills',
                builder: (context, state) => const DrillsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/speak',
                builder: (context, state) => const SpeakScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/lab-sync',
                builder: (context, state) => const LabSyncScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cohort',
                builder: (context, state) => const CohortScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/drills/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'adaptive_warmup';
          return DrillRunnerScreen(drillId: id);
        },
      ),
      GoRoute(
        path: '/streak',
        pageBuilder: (context, state) => const MaterialPage(
          fullscreenDialog: true,
          child: StreakCelebrationScreen(),
        ),
      ),
    ],
  );
});

class _AppShellScaffold extends StatelessWidget {
  const _AppShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        backgroundColor: AppColors.cardWhite,
        indicatorColor: AppColors.primaryTealSoft,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.primaryTealDark),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz_rounded, color: AppColors.primaryTealDark),
            label: 'Drills',
          ),
          NavigationDestination(
            icon: Icon(Icons.mic_none_rounded),
            selectedIcon: Icon(Icons.mic_rounded, color: AppColors.primaryTealDark),
            label: 'Speak',
          ),
          NavigationDestination(
            icon: Icon(Icons.sync_rounded),
            selectedIcon: Icon(Icons.sync_rounded, color: AppColors.primaryTealDark),
            label: 'Lab Sync',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded, color: AppColors.primaryTealDark),
            label: 'Cohort',
          ),
        ],
      ),
    );
  }
}
