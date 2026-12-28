import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/models/toefl_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class SpeakScreen extends ConsumerStatefulWidget {
  const SpeakScreen({super.key});

  @override
  ConsumerState<SpeakScreen> createState() => _SpeakScreenState();
}

class _SpeakScreenState extends ConsumerState<SpeakScreen> {
  static const int _maxSeconds = 60;
  static const List<String> _liveSegments = [
    'The professor explains how urban heat islands...',
    'raise nighttime city temperatures compared to rural areas,',
    'mainly due to dark asphalt surfaces and reduced vegetation.',
  ];

  bool _isRecording = false;
  bool _isDiagnosing = false;
  int _seconds = 0;
  Timer? _timer;
  String _transcript = 'Tap the microphone to start your 60-second summary.';
  SpeakingDiagnostic? _diagnostic;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatTimer(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s / 01:00';
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopAndDiagnose();
      return;
    }

    final status = await Permission.microphone.status;
    if (!status.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) {
        if (mounted) {
          await _showMicRationaleDialog(permanentlyDenied: result.isPermanentlyDenied);
        }
        return;
      }
    }

    setState(() {
      _isRecording = true;
      _seconds = 0;
      _diagnostic = null;
      _transcript = 'Listening...';
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_seconds >= _maxSeconds) {
        _stopAndDiagnose();
        return;
      }
      setState(() {
        _seconds++;
        if (_seconds >= 2 && _seconds < 5) {
          _transcript = _liveSegments[0];
        } else if (_seconds >= 5 && _seconds < 9) {
          _transcript = '${_liveSegments[0]} ${_liveSegments[1]}';
        } else if (_seconds >= 9) {
          _transcript = _liveSegments.join(' ');
        }
      });
    });
  }

  Future<void> _stopAndDiagnose() async {
    _timer?.cancel();
    setState(() {
      _isRecording = false;
      _isDiagnosing = true;
    });

    final result = await ref
        .read(apiClientProvider)
        .diagnoseSpeaking(
          questionId: 'q_sp_1',
          drillId: 'speaking_summary',
          durationSec: _seconds == 0 ? 15 : _seconds,
        );

    ref
        .read(profileProvider.notifier)
        .updateAiCreditsUsed(result.creditsUsed);

    if (!mounted) return;
    setState(() {
      _isDiagnosing = false;
      _transcript = result.transcript;
      _diagnostic = result;
    });

    _showDiagnosticSheet(result);
  }

  Future<void> _showMicRationaleDialog({required bool permanentlyDenied}) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Microphone Access Needed'),
        content: const Text(
          'TOEFL Speaking Lab needs microphone access to record your academic summary and provide pronunciation & coherence feedback.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Not Now'),
          ),
          if (permanentlyDenied)
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
        ],
      ),
    );
  }

  void _showDiagnosticSheet(SpeakingDiagnostic diag) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) => _SpeakingDiagnosticSheet(diagnostic: diag),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    final remaining = profile?.aiCreditsRemaining ?? 18;
    final limit = profile?.aiCreditsLimit ?? 25;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          CompactHeader(
            title: 'Speaking Lab',
            subtitle: 'AI Diagnostic Credits: $remaining / $limit left',
            trailing: BandBadge(
              label: '$remaining / $limit left',
              tone: BandBadgeTone.lime,
              icon: Icons.bolt_rounded,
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
                const BandBadge(
                  label: 'TASK 2 • LECTURE SUMMARY',
                  tone: BandBadgeTone.teal,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Academic Lecture Summary', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Explain how urban green roofs and reflective materials reduce nighttime heat islands in cities.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AudioWaveformPlayer(
            isPlaying: _isRecording,
            progress: _seconds / _maxSeconds,
            durationLabel: _formatTimer(_seconds),
            onPlayPause: _toggleRecording,
            accentColor: _isRecording ? AppColors.errorCoral : AppColors.primaryTeal,
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryCtaButton(
            label: _isRecording
                ? 'Stop & Run AI Diagnostic'
                : 'Start Recording Response',
            leadingIcon: _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
            variant: _isRecording ? PrimaryCtaVariant.lime : PrimaryCtaVariant.teal,
            isLoading: _isDiagnosing,
            onPressed: _toggleRecording,
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Live AI Transcript', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _transcript,
                  style: textTheme.bodyMedium?.copyWith(
                    color: _isRecording
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (_diagnostic != null) ...[
            const SizedBox(height: AppSpacing.lg),
            MetricCard(
              title: 'Estimated Band ${_diagnostic!.bandScore.toStringAsFixed(1)} / 6.0',
              meta:
                  'Pronunciation ${_diagnostic!.pronunciation}% • Coherence Band ${_diagnostic!.coherenceBand.toStringAsFixed(1)}',
              trailing: const BandBadge(
                label: 'View Sheet',
                tone: BandBadgeTone.teal,
              ),
              onTap: () => _showDiagnosticSheet(_diagnostic!),
            ),
          ],
        ],
      ),
    );
  }
}

class _SpeakingDiagnosticSheet extends StatelessWidget {
  const _SpeakingDiagnosticSheet({required this.diagnostic});

  final SpeakingDiagnostic diagnostic;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Speaking Diagnostic', style: textTheme.titleLarge),
                BandBadge(
                  label: 'Band ${diagnostic.bandScore.toStringAsFixed(1)} / 6.0',
                  tone: BandBadgeTone.teal,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            MetricCard(
              title: 'Pronunciation',
              meta: 'Clarity & stress accuracy',
              trailing: BandBadge(
                label: '${diagnostic.pronunciation}%',
                tone: BandBadgeTone.success,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            MetricCard(
              title: 'Coherence',
              meta: 'Idea flow & transitions',
              trailing: BandBadge(
                label: 'Band ${diagnostic.coherenceBand.toStringAsFixed(1)}',
                tone: BandBadgeTone.teal,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            MetricCard(
              title: 'Lexical Resource',
              meta: 'Academic vocabulary range',
              trailing: BandBadge(
                label: diagnostic.lexicalResourceLabel,
                tone: BandBadgeTone.lime,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FeedbackBanner(
              title: 'AI Coach Note',
              reason: diagnostic.feedback,
              tone: FeedbackTone.info,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'AI Diagnostic Credits: ${diagnostic.creditsRemaining} / ${diagnostic.creditsLimit} left',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
