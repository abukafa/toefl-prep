import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

/// Route `/admin/overview`.
class AdminOverviewPage extends ConsumerWidget {
  const AdminOverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(cohortAnalyticsProvider);
    final textTheme = Theme.of(context).textTheme;
    return analyticsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FeedbackBanner(
              title: 'Failed to load cohort overview',
              reason: err.toString(),
              tone: FeedbackTone.error,
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryCtaButton(
              label: 'Retry',
              isFullWidth: false,
              onPressed: () => ref.invalidate(cohortAnalyticsProvider),
            ),
          ],
        ),
      ),
      data: (analytics) => ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          CompactHeader(
            title: 'Cohort Overview',
            subtitle: analytics.cohortName,
            trailing: PrimaryCtaButton(
              label: 'Export CSV',
              isFullWidth: false,
              leadingIcon: Icons.download_rounded,
              onPressed: () => context.go('/admin/reports'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final columns = maxWidth >= 960
                  ? 4
                  : maxWidth >= 560
                      ? 2
                      : 1;
              final cardWidth =
                  (maxWidth - (columns - 1) * AppSpacing.md) / columns;

              final cards = [
                MetricCard(
                  title: '${analytics.activeStudents}',
                  meta: 'Active Students',
                  trailing: const BandBadge(
                    label: 'Cohort',
                    tone: BandBadgeTone.teal,
                  ),
                ),
                MetricCard(
                  title: analytics.averageBand.toStringAsFixed(1),
                  meta: 'Average Band',
                  trailing: const BandBadge(
                    label: '1.0–6.0',
                    tone: BandBadgeTone.lime,
                  ),
                ),
                MetricCard(
                  title: '${analytics.targetAchievedPercent.toStringAsFixed(0)}%',
                  meta: 'Target Achieved',
                  trailing: const BandBadge(
                    label: 'On Track',
                    tone: BandBadgeTone.success,
                  ),
                ),
                MetricCard(
                  title: '${analytics.pendingAiReviews}',
                  meta: 'Pending AI Reviews',
                  trailing: const BandBadge(
                    label: 'Speaking',
                    tone: BandBadgeTone.neutral,
                  ),
                ),
              ];

              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final card in cards)
                    SizedBox(width: cardWidth, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: AppShadows.subtleCard,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cohort Skill Breakdown', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Reading',
                  bandScore: analytics.readingBand,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Listening',
                  bandScore: analytics.listeningBand,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Speaking',
                  bandScore: analytics.speakingBand,
                  fillColor: AppColors.accentLime,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Writing',
                  bandScore: analytics.writingBand,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

