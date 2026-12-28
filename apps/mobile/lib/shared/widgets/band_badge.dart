import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Variasi warna semantik untuk [BandBadge].
enum BandBadgeTone { teal, lime, success, warning, error, neutral }

/// Pill badge ringkas untuk skor band (1.0–6.0) atau label status singkat.
class BandBadge extends StatelessWidget {
  const BandBadge({
    super.key,
    required this.label,
    this.tone = BandBadgeTone.teal,
    this.icon,
  });

  final String label;
  final BandBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bgColor, fgColor, borderColor) = switch (tone) {
      BandBadgeTone.teal => (
        AppColors.primaryTealSoft,
        AppColors.primaryTealDark,
        AppColors.primaryTeal.withValues(alpha: 0.25),
      ),
      BandBadgeTone.lime => (
        AppColors.accentLimeBg,
        AppColors.textPrimary,
        AppColors.accentLime.withValues(alpha: 0.45),
      ),
      BandBadgeTone.success => (
        AppColors.successBg,
        AppColors.successEmerald,
        AppColors.successEmerald.withValues(alpha: 0.3),
      ),
      BandBadgeTone.warning => (
        AppColors.warningBg,
        AppColors.warningAmber,
        AppColors.warningAmber.withValues(alpha: 0.3),
      ),
      BandBadgeTone.error => (
        AppColors.errorBg,
        AppColors.errorCoral,
        AppColors.errorCoral.withValues(alpha: 0.3),
      ),
      BandBadgeTone.neutral => (
        AppColors.surfaceBg,
        AppColors.textMuted,
        AppColors.borderSubtle,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: borderColor,
          width: AppSizes.borderThin,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppSizes.iconSm - 2, color: fgColor),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fgColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
