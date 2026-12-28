import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../core/models/toefl_models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/audio_bytes_helper.dart';
import '../../shared/widgets/shared_widgets.dart';

class SpeakScreen extends ConsumerStatefulWidget {
  const SpeakScreen({super.key});

  @override
  ConsumerState<SpeakScreen> createState() => _SpeakScreenState();
}

class _SpeakScreenState extends ConsumerState<SpeakScreen> {
  static const int _maxSeconds = 60;
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  bool _isRecording = false;
  bool _isDiagnosing = false;
  bool _isPlayingPlayback = false;
  String? _recordedAudioUrl;
  int _seconds = 0;
  Timer? _timer;
  String _transcript = 'Tap the microphone to start your 60-second summary.';
  SpeakingDiagnostic? _diagnostic;

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlayingPlayback = state == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _player.dispose();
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

    if (_isPlayingPlayback) {
      await _player.stop();
    }

    bool hasMicPermission = false;
    if (kIsWeb) {
      hasMicPermission = await _recorder.hasPermission();
    } else {
      final status = await Permission.microphone.status;
      if (status.isGranted) {
        hasMicPermission = true;
      } else {
        final result = await Permission.microphone.request();
        hasMicPermission = result.isGranted;
        if (!hasMicPermission && mounted) {
          await _showMicRationaleDialog(
            permanentlyDenied: result.isPermanentlyDenied,
          );
          return;
        }
      }
    }

    if (!hasMicPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is required to record.'),
          ),
        );
      }
      return;
    }

    try {
      final tempPath = await buildTempAudioPath();
      await _recorder.start(
        RecordConfig(
          encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: tempPath,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start microphone: $e')),
        );
      }
      return;
    }

    setState(() {
      _isRecording = true;
      _recordedAudioUrl = null;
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
        _transcript = 'Recording... (${_seconds}s / ${_maxSeconds}s)';
      });
    });
  }

  Future<void> _stopAndDiagnose() async {
    _timer?.cancel();
    setState(() {
      _isRecording = false;
      _isDiagnosing = true;
    });

    try {
      final recordedPath = await _recorder.stop();
      String? uploadedStorageKey;
      String? uploadedCdnUrl;

      if (recordedPath != null && recordedPath.isNotEmpty) {
        final bytes = await readRecordedAudioBytes(recordedPath);
        if (bytes != null && bytes.isNotEmpty) {
          final uploaded = await ref
              .read(apiClientProvider)
              .presignAndUploadAudio(
                bytes: bytes,
                extension: kIsWeb ? 'webm' : 'wav',
                contentType: kIsWeb ? 'audio/webm' : 'audio/wav',
              );
          uploadedStorageKey = uploaded.storageKey;
          uploadedCdnUrl = uploaded.cdnUrl;
        }
      }

      final result = await ref
          .read(apiClientProvider)
          .diagnoseSpeaking(
            questionId: '6650a1b2c3d4e5f600000231',
            drillId: '6650a1b2c3d4e5f600000101',
            durationSec: _seconds == 0 ? 15 : _seconds,
            audioStorageKey: uploadedStorageKey,
          );

      ref
          .read(profileProvider.notifier)
          .updateAiCreditsUsed(result.creditsUsed);

      if (!mounted) return;
      setState(() {
        _isDiagnosing = false;
        _recordedAudioUrl = uploadedCdnUrl;
        _transcript = result.transcript;
        _diagnostic = result;
      });

      _showDiagnosticSheet(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDiagnosing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorCoral,
        ),
      );
    }
  }

  Future<void> _toggleWaveformPlaybackOrRecord() async {
    if (_isRecording || _recordedAudioUrl == null) {
      await _toggleRecording();
      return;
    }
    if (_isPlayingPlayback) {
      await _player.pause();
    } else {
      await _player.play(UrlSource(_recordedAudioUrl!));
    }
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
            isPlaying: _isRecording || _isPlayingPlayback,
            progress: _seconds / _maxSeconds,
            durationLabel: _formatTimer(_seconds),
            onPlayPause: _toggleWaveformPlaybackOrRecord,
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
