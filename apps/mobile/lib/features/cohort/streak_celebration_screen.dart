import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class StreakCelebrationScreen extends StatelessWidget {
  const StreakCelebrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.surfaceBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
              const Spacer(),
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryTeal, AppColors.primaryTealDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: AppShadows.subtleCard,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  size: 56,
                  color: AppColors.accentLimeSoft,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const BandBadge(
                label: 'BAND 6.0 MILESTONE',
                tone: BandBadgeTone.lime,
                icon: Icons.local_fire_department_rounded,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '7-Day Study Streak!',
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Consistent daily micro-drills keep you on track toward Band 6.0.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
              ),
              const Spacer(),
              PrimaryCtaButton(
                label: 'Keep Going',
                variant: PrimaryCtaVariant.teal,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
