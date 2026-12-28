import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Status visual untuk kartu opsi jawaban drill.
enum OptionTileState { normal, selected, correct, wrong }

/// Kartu opsi jawaban drill dengan 4 state: normal, selected, correct, wrong.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.optionKey,
    required this.label,
    this.state = OptionTileState.normal,
    this.onTap,
  });

  final String optionKey;
  final String label;
  final OptionTileState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.md);

    final (bgColor, borderColor, keyBg, keyFg, statusIcon) = switch (state) {
      OptionTileState.normal => (
        AppColors.cardWhite,
        AppColors.borderSubtle,
        AppColors.surfaceBg,
        AppColors.textPrimary,
        null,
      ),
      OptionTileState.selected => (
        AppColors.primaryTealSoft.withValues(alpha: 0.45),
        AppColors.primaryTeal,
        AppColors.primaryTeal,
        AppColors.cardWhite,
        null,
      ),
      OptionTileState.correct => (
        AppColors.successBg,
        AppColors.successEmerald,
        AppColors.successEmerald,
        AppColors.cardWhite,
        Icons.check_circle_rounded,
      ),
      OptionTileState.wrong => (
        AppColors.errorBg,
        AppColors.errorCoral,
        AppColors.errorCoral,
        AppColors.cardWhite,
        Icons.cancel_rounded,
      ),
    };

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border.all(
          color: borderColor,
          width: state == OptionTileState.normal
              ? AppSizes.borderThin
              : AppSizes.borderMedium,
        ),
        boxShadow: state == OptionTileState.normal ? AppShadows.subtleCard : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Container(
                  width: AppSizes.optionKeySize,
                  height: AppSizes.optionKeySize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: keyBg,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    optionKey,
                    style: textTheme.labelMedium?.copyWith(
                      color: keyFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: state == OptionTileState.normal
                          ? FontWeight.w500
                          : FontWeight.w600,
                    ),
                  ),
                ),
                if (statusIcon != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    statusIcon,
                    size: AppSizes.iconMd,
                    color: borderColor,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
