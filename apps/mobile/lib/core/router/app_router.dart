import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cohort/cohort_screen.dart';
import '../../features/cohort/streak_celebration_screen.dart';
import '../../features/drills/drill_runner_screen.dart';
import '../../features/drills/drills_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/lab_sync/lab_sync_screen.dart';
import '../../features/speak/speak_screen.dart';
import '../theme/app_tokens.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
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
