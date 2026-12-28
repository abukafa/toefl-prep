import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Bar progres horizontal ringkas dengan label skill dan angka band (mis. Reading 4.9).
class SkillProgressBar extends StatelessWidget {
  const SkillProgressBar({
    super.key,
    required this.label,
    required this.bandScore,
    this.maxBand = 6.0,
    this.fillColor = AppColors.primaryTeal,
    this.trackColor = AppColors.borderSubtle,
    this.onTap,
  });

  final String label;
  final double bandScore;
  final double maxBand;
  final Color fillColor;
  final Color trackColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ratio = maxBand <= 0 ? 0.0 : (bandScore / maxBand).clamp(0.0, 1.0);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              bandScore.toStringAsFixed(1),
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.primaryTealDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: AppSizes.progressBarHeight,
            backgroundColor: trackColor,
            valueColor: AlwaysStoppedAnimation<Color>(fillColor),
          ),
        ),
      ],
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: content,
      ),
    );
  }
}
