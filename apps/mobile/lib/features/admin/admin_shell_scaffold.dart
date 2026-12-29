import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

/// Responsive shell scaffold for `/admin/*` routes.
class AdminShellScaffold extends ConsumerWidget {
  const AdminShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _goToBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: AppColors.surfaceBg,
      appBar: isWide
          ? null
          : AppBar(
              title: Row(
                children: [
                  UserAvatar(
                    imageUrl: profile?.avatarUrl,
                    name: profile?.name ?? 'Staff',
                    size: 32,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Text('TOEFL Lab'),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
              ],
            ),
      drawer: isWide
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    ListTile(
                      title: Text(
                        'Master Data & Lab',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const Divider(),
                    _SidebarTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Users',
                      selected: currentIndex == 5,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(5);
                      },
                    ),
                    _SidebarTile(
                      icon: Icons.groups_outlined,
                      label: 'Kelas / Cohorts',
                      selected: currentIndex == 6,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(6);
                      },
                    ),
                    _SidebarTile(
                      icon: Icons.tune_rounded,
                      label: 'Band & Scoring',
                      selected: currentIndex == 7,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(7);
                      },
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: currentIndex <= 5 ? currentIndex : 0,
              onDestinationSelected: _goToBranch,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  label: 'Board',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_books_outlined),
                  label: 'Quest',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bolt_rounded),
                  label: 'Drills',
                ),
                NavigationDestination(
                  icon: Icon(Icons.computer_rounded),
                  label: 'Mock',
                ),
                NavigationDestination(
                  icon: Icon(Icons.download_rounded),
                  label: 'Export',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline_rounded),
                  label: 'Users',
                ),
              ],
            ),
      body: SafeArea(
        child: Row(
          children: [
            if (isWide)
              Container(
                width: 240,
                decoration: const BoxDecoration(
                  color: AppColors.cardWhite,
                  border: Border(
                    right: BorderSide(color: AppColors.borderSubtle),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: [
                          UserAvatar(
                            imageUrl: profile?.avatarUrl,
                            name: profile?.name ?? 'Staff',
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.name ?? 'Lab & Cohort',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                BandBadge(
                                  label: (profile?.role ?? 'staff').toUpperCase(),
                                  tone: BandBadgeTone.teal,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    _SidebarTile(
                      icon: Icons.dashboard_rounded,
                      label: 'Overview',
                      selected: currentIndex == 0,
                      onTap: () => _goToBranch(0),
                    ),
                    _SidebarTile(
                      icon: Icons.library_books_rounded,
                      label: 'Question Bank',
                      selected: currentIndex == 1,
                      onTap: () => _goToBranch(1),
                    ),
                    _SidebarTile(
                      icon: Icons.bolt_rounded,
                      label: 'Drill Packs',
                      selected: currentIndex == 2,
                      onTap: () => _goToBranch(2),
                    ),
                    _SidebarTile(
                      icon: Icons.computer_rounded,
                      label: 'Full Mock Lab',
                      selected: currentIndex == 3,
                      onTap: () => _goToBranch(3),
                    ),
                    _SidebarTile(
                      icon: Icons.download_rounded,
                      label: 'Export Reports',
                      selected: currentIndex == 4,
                      onTap: () => _goToBranch(4),
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.xs,
                      ),
                      child: Text(
                        'MASTER DATA',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    _SidebarTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Users',
                      selected: currentIndex == 5,
                      onTap: () => _goToBranch(5),
                    ),
                    _SidebarTile(
                      icon: Icons.groups_outlined,
                      label: 'Kelas / Cohorts',
                      selected: currentIndex == 6,
                      onTap: () => _goToBranch(6),
                    ),
                    _SidebarTile(
                      icon: Icons.tune_rounded,
                      label: 'Band & Scoring',
                      selected: currentIndex == 7,
                      onTap: () => _goToBranch(7),
                    ),
                    const Spacer(),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.errorCoral,
                      ),
                      title: Text(
                        'Sign Out',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.errorCoral,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        profile?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                    ),
                  ],
                ),
              ),
            Expanded(child: navigationShell),
          ],
        ),
      ),
    );
  }
}


class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? AppColors.primaryTealDark : AppColors.textMuted,
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: selected ? AppColors.primaryTealDark : AppColors.textPrimary,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: selected,
      selectedTileColor: AppColors.primaryTealSoft,
      onTap: onTap,
    );
  }
}

