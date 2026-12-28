import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class DrillsScreen extends ConsumerStatefulWidget {
  const DrillsScreen({super.key});

  @override
  ConsumerState<DrillsScreen> createState() => _DrillsScreenState();
}

class _DrillsScreenState extends ConsumerState<DrillsScreen> {
  static const List<(String, String)> _sections = [
    ('all', 'All'),
    ('reading', 'Reading'),
    ('listening', 'Listening'),
    ('speaking', 'Speaking'),
    ('writing', 'Writing'),
  ];

  String _selectedSection = 'all';

  @override
  Widget build(BuildContext context) {
    final drillsAsync = ref.watch(drillsProvider(_selectedSection));
    final cachedIds = ref.watch(cachedDrillIdsProvider);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: CompactHeader(
              title: 'Practice Drills',
              subtitle: 'Adaptive micro-drills & mocks',
              trailing: BandBadge(
                label: '${cachedIds.length} Offline',
                tone: BandBadgeTone.teal,
                icon: Icons.download_done_rounded,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              itemCount: _sections.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final (key, label) = _sections[index];
                final isSelected = _selectedSection == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedSection = key),
                  selectedColor: AppColors.primaryTealSoft,
                  backgroundColor: AppColors.cardWhite,
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.primaryTeal
                        : AppColors.borderSubtle,
                  ),
                  labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: isSelected
                        ? AppColors.primaryTealDark
                        : AppColors.textMuted,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: drillsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FeedbackBanner(
                      title: 'Unable to load drills',
                      reason: err.toString(),
                      tone: FeedbackTone.error,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrimaryCtaButton(
                      label: 'Retry',
                      onPressed: () =>
                          ref.invalidate(drillsProvider(_selectedSection)),
                    ),
                  ],
                ),
              ),
              data: (drills) {
                if (drills.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: Center(
                      child: FeedbackBanner(
                        title: 'No drills available',
                        reason: 'No published drills found for this section.',
                        tone: FeedbackTone.info,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: drills.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final drill = drills[index];
                    final isCached = cachedIds.contains(drill.id);
                    return MetricCard(
                      title: drill.title,
                      meta: drill.metaLabel,
                      leading: Container(
                        width: AppSizes.playButtonSize,
                        height: AppSizes.playButtonSize,
                        decoration: BoxDecoration(
                          color: AppColors.primaryTealSoft,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(
                          _iconForSection(drill.section),
                          color: AppColors.primaryTealDark,
                          size: AppSizes.iconMd,
                        ),
                      ),
                      trailing: BandBadge(
                        label: isCached
                            ? 'OFFLINE'
                            : drill.section.toUpperCase(),
                        tone: isCached
                            ? BandBadgeTone.success
                            : BandBadgeTone.neutral,
                      ),
                      onTap: () => context.push('/drills/${drill.id}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForSection(String section) {
    return switch (section) {
      'reading' => Icons.menu_book_rounded,
      'listening' => Icons.headphones_rounded,
      'speaking' => Icons.mic_rounded,
      'writing' => Icons.edit_note_rounded,
      _ => Icons.auto_awesome_rounded,
    };
  }
}
