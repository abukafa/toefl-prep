import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    final drillsAsync = ref.watch(drillsProvider('all'));
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FeedbackBanner(
                title: 'Unable to load profile',
                reason: err.toString(),
                tone: FeedbackTone.error,
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryCtaButton(
                label: 'Retry',
                onPressed: () {
                  ref.invalidate(profileProvider);
                  ref.invalidate(drillsProvider('all'));
                },
              ),
            ],
          ),
        ),
        data: (profile) {
          final allDrills = drillsAsync.value ?? const [];
          final warmupDrill = allDrills
                  .where((d) => d.type == 'adaptive_warmup')
                  .firstOrNull ??
              allDrills.firstOrNull;
          final nextUpDrills = allDrills
              .where((d) => d.id != warmupDrill?.id)
              .take(2)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CompactHeader(
                leading: UserAvatar(
                  imageUrl: profile.avatarUrl,
                  name: profile.name,
                ),
                title: 'Hi, ${profile.name}',
                subtitle: '${profile.streakDays}-day study streak',
                trailing: BandBadge(
                  label: 'Target Band ${profile.targetBand.toStringAsFixed(1)}',
                  tone: BandBadgeTone.teal,
                  icon: Icons.flag_rounded,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _TargetProgressCard(
                currentBand: profile.currentBand,
                targetBand: profile.targetBand,
                bandGap: profile.bandGap,
                todayMinutes: profile.todayMinutes,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Adaptive TOEFL Warmup',
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.cardWhite,
                          ),
                        ),
                        const BandBadge(
                          label: '5 min',
                          tone: BandBadgeTone.lime,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Mixed • Reading, Listening & Writing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryTealSoft,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    PrimaryCtaButton(
                      label: 'Continue',
                      variant: PrimaryCtaVariant.lime,
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: warmupDrill == null
                          ? null
                          : () => context.push('/drills/${warmupDrill.id}'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Next Up', style: textTheme.titleMedium),
                  TextButton(
                    onPressed: () => context.go('/drills'),
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              MetricCard(
                title: 'App & Band Guide',
                meta: 'Scoring method & section instructions',
                leading: Container(
                  width: AppSizes.playButtonSize,
                  height: AppSizes.playButtonSize,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTealSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.primaryTealDark,
                    size: AppSizes.iconLg,
                  ),
                ),
                trailing: const BandBadge(
                  label: 'Guide',
                  tone: BandBadgeTone.teal,
                ),
                onTap: () => showInstructionGuideModal(context),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (drillsAsync.hasError)
                FeedbackBanner(
                  title: 'Unable to load drills',
                  reason: 'Tap Retry to reload practice modules.',
                  tone: FeedbackTone.error,
                )
              else if (nextUpDrills.isEmpty)
                const FeedbackBanner(
                  title: 'No additional drills yet',
                  reason: 'New practice packs published by admin will appear here.',
                  tone: FeedbackTone.info,
                )
              else
                for (final drill in nextUpDrills) ...[
                MetricCard(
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
                      drill.section == 'listening'
                          ? Icons.headphones_rounded
                          : Icons.menu_book_rounded,
                      color: AppColors.primaryTealDark,
                      size: AppSizes.iconMd,
                    ),
                  ),
                  trailing: BandBadge(
                    label: drill.section.toUpperCase(),
                    tone: BandBadgeTone.neutral,
                  ),
                  onTap: () => context.push('/drills/${drill.id}'),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TargetProgressCard extends StatelessWidget {
  const _TargetProgressCard({
    required this.currentBand,
    required this.targetBand,
    required this.bandGap,
    required this.todayMinutes,
  });

  final double currentBand;
  final double targetBand;
  final double bandGap;
  final int todayMinutes;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final progress = (currentBand / targetBand).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.borderSubtle,
          width: AppSizes.borderThin,
        ),
        boxShadow: AppShadows.subtleCard,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: CustomPaint(
              painter: _BandRingPainter(progress: progress),
              child: Center(
                child: Text(
                  currentBand.toStringAsFixed(1),
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.primaryTealDark,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Target Progress', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '+${bandGap.toStringAsFixed(1)} to Target • $todayMinutes min today',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          BandBadge(
            label: '$todayMinutes min',
            tone: BandBadgeTone.success,
            icon: Icons.schedule_rounded,
          ),
        ],
      ),
    );
  }
}

class _BandRingPainter extends CustomPainter {
  _BandRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 5;
    const strokeWidth = 7.0;

    final trackPaint = Paint()
      ..color = AppColors.primaryTealSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final fillPaint = Paint()
      ..color = AppColors.primaryTeal
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BandRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
