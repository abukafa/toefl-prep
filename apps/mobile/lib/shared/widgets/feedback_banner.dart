import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Variasi semantik untuk [FeedbackBanner].
enum FeedbackTone { success, error, warning, info }

/// Kartu umpan balik ringkas: ikon + judul singkat + 1 kalimat alasan.
class FeedbackBanner extends StatelessWidget {
  const FeedbackBanner({
    super.key,
    required this.title,
    required this.reason,
    this.tone = FeedbackTone.success,
    this.icon,
  });

  final String title;
  final String reason;
  final FeedbackTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final (bgColor, accentColor, defaultIcon) = switch (tone) {
      FeedbackTone.success => (
        AppColors.successBg,
        AppColors.successEmerald,
        Icons.check_circle_rounded,
      ),
      FeedbackTone.error => (
        AppColors.errorBg,
        AppColors.errorCoral,
        Icons.error_rounded,
      ),
      FeedbackTone.warning => (
        AppColors.warningBg,
        AppColors.warningAmber,
        Icons.info_rounded,
      ),
      FeedbackTone.info => (
        AppColors.primaryTealSoft.withValues(alpha: 0.45),
        AppColors.primaryTealDark,
        Icons.lightbulb_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: AppSizes.borderThin,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ?? defaultIcon,
            size: AppSizes.iconLg,
            color: accentColor,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
