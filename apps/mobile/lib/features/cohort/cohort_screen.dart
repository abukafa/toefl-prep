import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/toefl_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class CohortScreen extends ConsumerWidget {
  const CohortScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(cohortAnalyticsProvider);
    final profile = ref.watch(profileProvider).value;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: analyticsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FeedbackBanner(
                title: 'Unable to load analytics',
                reason: err.toString(),
                tone: FeedbackTone.error,
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryCtaButton(
                label: 'Retry',
                onPressed: () => ref.invalidate(cohortAnalyticsProvider),
              ),
            ],
          ),
        ),
        data: (analytics) {
          final voiceConsent = profile?.voiceRetentionConsent ?? true;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CompactHeader(
                leading: UserAvatar(
                  imageUrl: profile?.avatarUrl,
                  name: profile?.name ?? analytics.cohortName,
                ),
                title: 'Cohort & Analytics',
                subtitle: analytics.cohortName,
                trailing: BandBadge(
                  label: '${analytics.activeStudents} Students',
                  tone: BandBadgeTone.teal,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryTeal, AppColors.primaryTealDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  boxShadow: AppShadows.subtleCard,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Band: ${analytics.averageBand.toStringAsFixed(1)}',
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.cardWhite,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${analytics.targetAchievedPercent.toStringAsFixed(0)}% cohort on target',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.primaryTealSoft,
                          ),
                        ),
                      ],
                    ),
                    const BandBadge(
                      label: 'Goal 6.0',
                      tone: BandBadgeTone.lime,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('7-Day Band Trend', style: textTheme.titleMedium),
                        const BandBadge(
                          label: 'Mon – Sun',
                          tone: BandBadgeTone.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      height: 132,
                      width: double.infinity,
                      child: analytics.bandTrend.isEmpty
                          ? Center(
                              child: Text(
                                'No trend data available yet.',
                                style: textTheme.bodySmall,
                              ),
                            )
                          : CustomPaint(
                              painter: _BandTrendChartPainter(
                                points: analytics.bandTrend,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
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
                    Text('Skill Breakdown', style: textTheme.titleMedium),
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
              const SizedBox(height: AppSpacing.lg),
              MetricCard(
                title: '7-Day Study Streak!',
                meta: 'Tap to view Band 6.0 milestone',
                leading: Container(
                  width: AppSizes.playButtonSize,
                  height: AppSizes.playButtonSize,
                  decoration: BoxDecoration(
                    color: AppColors.accentLimeBg,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: AppColors.warningAmber,
                    size: AppSizes.iconLg,
                  ),
                ),
                trailing: const BandBadge(
                  label: 'Band 6.0',
                  tone: BandBadgeTone.lime,
                ),
                onTap: () => context.push('/streak'),
              ),
              const SizedBox(height: AppSpacing.md),
              const MetricCard(
                title: 'UPT Bahasa Poltekkes Tasikmalaya',
                meta: 'Campus License • Active',
                trailing: BandBadge(
                  label: 'Verified',
                  tone: BandBadgeTone.success,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              MetricCard(
                title: 'Privacy & Audio Retention Consent',
                meta: 'Allow AI speaking diagnostics & campus analytics',
                trailing: Switch.adaptive(
                  value: voiceConsent,
                  activeColor: AppColors.primaryTeal,
                  onChanged: (val) => ref
                      .read(profileProvider.notifier)
                      .setVoiceRetentionConsent(val),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              MetricCard(
                title: 'Sign Out',
                meta: profile?.email ?? '',
                trailing: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.errorCoral,
                ),
                onTap: () => ref.read(authControllerProvider.notifier).logout(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BandTrendChartPainter extends CustomPainter {
  _BandTrendChartPainter({required this.points});

  final List<BandTrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const double maxBand = 6.0;
    const double labelHeight = 22.0;
    final double chartHeight = size.height - labelHeight;
    final double slotWidth = size.width / points.length;
    final double barWidth = (slotWidth * 0.44).clamp(12.0, 26.0);

    final trackPaint = Paint()..color = AppColors.surfaceBg;
    final barPaint = Paint()..color = AppColors.primaryTeal;
    final peakPaint = Paint()..color = AppColors.accentLime;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final ratio = (point.averageBand / maxBand).clamp(0.0, 1.0);
      final left = (slotWidth * i) + (slotWidth - barWidth) / 2;

      final trackRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, barWidth, chartHeight),
        const Radius.circular(AppRadius.sm),
      );
      canvas.drawRRect(trackRect, trackPaint);

      final barHeight = chartHeight * ratio;
      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, chartHeight - barHeight, barWidth, barHeight),
        const Radius.circular(AppRadius.sm),
      );
      canvas.drawRRect(barRect, i == points.length - 1 ? peakPaint : barPaint);

      textPainter.text = TextSpan(
        text: point.dayLabel,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: AppFontSizes.xs,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          left + (barWidth - textPainter.width) / 2,
          chartHeight + AppSpacing.xs,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BandTrendChartPainter oldDelegate) =>
      oldDelegate.points != points;
}
