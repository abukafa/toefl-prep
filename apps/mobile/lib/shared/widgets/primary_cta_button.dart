import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Varian warna untuk [PrimaryCtaButton].
enum PrimaryCtaVariant { teal, lime }

/// Tombol aksi utama full-width atau pill dengan varian Teal atau Lime.
class PrimaryCtaButton extends StatelessWidget {
  const PrimaryCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PrimaryCtaVariant.teal,
    this.isFullWidth = true,
    this.isPill = true,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final PrimaryCtaVariant variant;
  final bool isFullWidth;
  final bool isPill;
  final bool isLoading;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;
    final (bgColor, fgColor) = switch (variant) {
      PrimaryCtaVariant.teal => (AppColors.primaryTeal, AppColors.cardWhite),
      PrimaryCtaVariant.lime => (AppColors.accentLime, AppColors.textPrimary),
    };

    final borderRadius = BorderRadius.circular(
      isPill ? AppRadius.pill : AppRadius.md,
    );

    final button = ElevatedButton(
      onPressed: isDisabled ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        disabledBackgroundColor: AppColors.borderSubtle,
        disabledForegroundColor: AppColors.textMuted,
        elevation: 0,
        minimumSize: Size(
          isFullWidth ? double.infinity : 0,
          AppSizes.buttonHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        shape: RoundedRectangleBorder(borderRadius: borderRadius),
      ),
      child: isLoading
          ? SizedBox(
              width: AppSizes.iconMd,
              height: AppSizes.iconMd,
              child: CircularProgressIndicator(
                strokeWidth: AppSizes.borderMedium,
                valueColor: AlwaysStoppedAnimation<Color>(fgColor),
              ),
            )
          : Row(
              mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: AppSizes.iconMd, color: fgColor),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: isDisabled ? AppColors.textMuted : fgColor,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(trailingIcon, size: AppSizes.iconMd, color: fgColor),
                ],
              ],
            ),
    );

    return isFullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}
