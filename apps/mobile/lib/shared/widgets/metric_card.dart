import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Kartu putih ber-shadow halus + border 1px.
/// Mendukung maksimal 1 judul pendek + 1 baris meta + 1 trailing/CTA.
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.title,
    this.meta,
    this.trailing,
    this.leading,
    this.onTap,
    this.padding,
    this.backgroundColor,
    this.borderColor,
  });

  final String title;
  final String? meta;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.md);

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.cardWhite,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? AppColors.borderSubtle,
          width: AppSizes.borderThin,
        ),
        boxShadow: AppShadows.subtleCard,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      if (meta != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          meta!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
