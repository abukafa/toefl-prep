import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Visualizer gelombang audio animasi/interaktif ringan untuk Speaking & Listening.
class AudioWaveformPlayer extends StatefulWidget {
  const AudioWaveformPlayer({
    super.key,
    required this.isPlaying,
    required this.progress,
    required this.durationLabel,
    this.onPlayPause,
    this.onSeek,
    this.amplitudes,
    this.accentColor = AppColors.primaryTeal,
  });

  final bool isPlaying;
  final double progress;
  final String durationLabel;
  final VoidCallback? onPlayPause;
  final ValueChanged<double>? onSeek;
  final List<double>? amplitudes;
  final Color accentColor;

  @override
  State<AudioWaveformPlayer> createState() => _AudioWaveformPlayerState();
}

class _AudioWaveformPlayerState extends State<AudioWaveformPlayer>
    with SingleTickerProviderStateMixin {
  static const List<double> _defaultAmplitudes = [
    0.35, 0.65, 0.45, 0.85, 0.55, 0.95, 0.40, 0.75,
    0.60, 0.90, 0.50, 0.70, 0.30, 0.80, 0.65, 0.45,
    0.85, 0.55, 0.70, 0.40, 0.60, 0.75, 0.45, 0.35,
  ];

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AudioWaveformPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details, double width) {
    if (widget.onSeek == null || width <= 0) return;
    final ratio = (details.localPosition.dx / width).clamp(0.0, 1.0);
    widget.onSeek!(ratio);
  }

  @override
  Widget build(BuildContext context) {
    final bars = widget.amplitudes ?? _defaultAmplitudes;
    final clampedProgress = widget.progress.clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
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
          InkWell(
            onTap: widget.onPlayPause,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Container(
              width: AppSizes.playButtonSize,
              height: AppSizes.playButtonSize,
              decoration: BoxDecoration(
                color: widget.accentColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                color: AppColors.cardWhite,
                size: AppSizes.iconLg,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      _handleTapDown(details, constraints.maxWidth),
                  child: SizedBox(
                    height: AppSizes.waveformHeight,
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: List.generate(bars.length, (index) {
                            final base = bars[index].clamp(0.2, 1.0);
                            final wave = widget.isPlaying
                                ? 0.78 +
                                    0.22 *
                                        math.sin(
                                          (_controller.value * 2 * math.pi) +
                                              (index * 0.45),
                                        )
                                : 1.0;
                            final height =
                                (AppSizes.waveformHeight * base * wave).clamp(
                              AppSpacing.xs,
                              AppSizes.waveformHeight,
                            );
                            final isActive =
                                (index / bars.length) <= clampedProgress;

                            return Container(
                              width: AppSpacing.xs - 1,
                              height: height,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? widget.accentColor
                                    : AppColors.borderSubtle,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            widget.durationLabel,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
