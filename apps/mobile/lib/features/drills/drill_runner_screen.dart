import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/toefl_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class DrillRunnerScreen extends ConsumerStatefulWidget {
  const DrillRunnerScreen({super.key, required this.drillId});

  final String drillId;

  @override
  ConsumerState<DrillRunnerScreen> createState() => _DrillRunnerScreenState();
}

class _DrillRunnerScreenState extends ConsumerState<DrillRunnerScreen> {
  int _currentIndex = 0;
  String? _selectedOptionId;
  AttemptResult? _attemptResult;
  bool _isSubmitting = false;
  bool _isCompleted = false;
  int _correctCount = 0;
  int _elapsedSeconds = 0;
  Timer? _timer;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final TextEditingController _writingController = TextEditingController();
  bool _isPlayingAudio = false;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isCompleted) return;
      setState(() => _elapsedSeconds++);
    });
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlayingAudio = state == PlayerState.playing);
    });
    _audioPlayer.onPositionChanged.listen((pos) {
      if (!mounted) return;
      setState(() => _audioPosition = pos);
    });
    _audioPlayer.onDurationChanged.listen((dur) {
      if (!mounted) return;
      setState(() => _audioDuration = dur);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audioPlayer.dispose();
    _writingController.dispose();
    super.dispose();
  }

  String _formatTimer(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _selectOption(DrillPack drill, QuestionItem question, String optionId) async {
    if (_attemptResult != null || _isSubmitting) return;

    setState(() {
      _selectedOptionId = optionId;
      _isSubmitting = true;
    });

    final result = await ref
        .read(apiClientProvider)
        .submitAttempt(
          drillId: drill.id,
          questionId: question.id,
          userResponse: optionId,
          durationSec: _elapsedSeconds,
        );

    if (!mounted) return;
    setState(() {
      _attemptResult = result;
      _isSubmitting = false;
      if (result.isCorrect) _correctCount++;
    });
  }

  int _wordCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _submitWriting(DrillPack drill, QuestionItem question) async {
    final text = _writingController.text.trim();
    if (_attemptResult != null || _isSubmitting || text.isEmpty) return;

    setState(() => _isSubmitting = true);

    final result = await ref
        .read(apiClientProvider)
        .submitAttempt(
          drillId: drill.id,
          questionId: question.id,
          userResponse: text,
          durationSec: _elapsedSeconds,
        );

    if (!mounted) return;
    setState(() {
      _attemptResult = result;
      _isSubmitting = false;
      if (result.isCorrect) _correctCount++;
    });
  }

  Future<void> _nextQuestion(DrillPack drill) async {
    await _audioPlayer.stop();
    if (_currentIndex + 1 < drill.questions.length) {
      _writingController.clear();
      setState(() {
        _currentIndex++;
        _selectedOptionId = null;
        _attemptResult = null;
        _audioPosition = Duration.zero;
        _audioDuration = Duration.zero;
      });
      return;
    }

    final addedMinutes = (_elapsedSeconds / 60).ceil().clamp(1, 30);
    await ref
        .read(profileProvider.notifier)
        .recordStudyProgress(
          addedMinutes: addedMinutes,
          updatedBand: _attemptResult?.updatedCurrentBand,
        );

    if (!mounted) return;
    setState(() => _isCompleted = true);
  }

  @override
  Widget build(BuildContext context) {
    final drillAsync = ref.watch(drillDetailProvider(widget.drillId));
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: drillAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FeedbackBanner(
                  title: 'Failed to load drill',
                  reason: err.toString(),
                  tone: FeedbackTone.error,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryCtaButton(
                  label: 'Retry',
                  onPressed: () =>
                      ref.invalidate(drillDetailProvider(widget.drillId)),
                ),
              ],
            ),
          ),
          data: (drill) {
            if (drill.questions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const FeedbackBanner(
                      title: 'No questions available',
                      reason: 'This drill pack currently has no published questions.',
                      tone: FeedbackTone.info,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrimaryCtaButton(
                      label: 'Back to Drills',
                      onPressed: () => context.pop(),
                    ),
                  ],
                ),
              );
            }

            if (_isCompleted) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const BandBadge(
                      label: 'DRILL COMPLETE',
                      tone: BandBadgeTone.success,
                      icon: Icons.check_circle_rounded,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      '$_correctCount / ${drill.questions.length} Correct',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Time: ${_formatTimer(_elapsedSeconds)}',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    PrimaryCtaButton(
                      label: 'Back to Drills',
                      onPressed: () => context.pop(),
                    ),
                  ],
                ),
              );
            }

            final question = drill.questions[_currentIndex];
            final total = drill.questions.length;
            final progress = (_currentIndex + 1) / total;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${_currentIndex + 1} / $total',
                                  style: textTheme.labelMedium,
                                ),
                                Text(
                                  _formatTimer(_elapsedSeconds),
                                  style: textTheme.labelMedium?.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: AppSizes.progressBarHeight,
                                backgroundColor: AppColors.borderSubtle,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.primaryTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    children: [
                      if (question.media != null &&
                          question.media!.cdnUrl.isNotEmpty) ...[
                        AudioWaveformPlayer(
                          isPlaying: _isPlayingAudio,
                          progress: _audioDuration.inMilliseconds > 0
                              ? (_audioPosition.inMilliseconds /
                                      _audioDuration.inMilliseconds)
                                  .clamp(0.0, 1.0)
                              : 0.0,
                          durationLabel: _formatTimer(
                            _audioDuration.inSeconds > 0
                                ? _audioDuration.inSeconds
                                : (question.media!.durationSec ?? 0),
                          ),
                          onPlayPause: () => _toggleListeningAudio(question.media!),
                          onSeek: (ratio) {
                            if (_audioDuration.inMilliseconds > 0) {
                              _audioPlayer.seek(
                                Duration(
                                  milliseconds:
                                      (_audioDuration.inMilliseconds * ratio)
                                          .round(),
                                ),
                              );
                            }
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (question.passage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            question.passage!,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      Text(question.prompt, style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.lg),
                      if (question.options.isEmpty) ...[
                        _buildWritingInput(drill, question, textTheme),
                      ] else ...[
                        for (var i = 0; i < question.options.length; i++) ...[
                          _buildOptionTile(drill, question, i),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                      if (_attemptResult != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        _buildFeedbackBanner(question),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
                if (_attemptResult != null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: PrimaryCtaButton(
                      label: _currentIndex + 1 < total
                          ? 'Continue to Next Question'
                          : 'Finish Drill',
                      onPressed: () => _nextQuestion(drill),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _toggleListeningAudio(MediaAsset media) async {
    if (_isPlayingAudio) {
      await _audioPlayer.pause();
      return;
    }
    try {
      final resolved = ref.read(apiClientProvider).resolveMediaUrl(media.cdnUrl);
      await _audioPlayer.play(UrlSource(resolved));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Audio stream unavailable; use the transcript below.'),
        ),
      );
    }
  }

  Widget _buildOptionTile(DrillPack drill, QuestionItem question, int index) {
    final option = question.options[index];
    final keyLetter = String.fromCharCode(65 + index);

    OptionTileState state = OptionTileState.normal;
    if (_attemptResult != null) {
      if (option.id == _attemptResult!.correctAnswer) {
        state = OptionTileState.correct;
      } else if (option.id == _selectedOptionId) {
        state = OptionTileState.wrong;
      }
    } else if (option.id == _selectedOptionId) {
      state = OptionTileState.selected;
    }

    return OptionTile(
      optionKey: keyLetter,
      label: option.label,
      state: state,
      onTap: () => _selectOption(drill, question, option.id),
    );
  }

  Widget _buildWritingInput(
    DrillPack drill,
    QuestionItem question,
    TextTheme textTheme,
  ) {
    final words = _wordCount(_writingController.text);
    final canSubmit =
        !_isSubmitting &&
        _attemptResult == null &&
        _writingController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (question.rubricHint != null &&
            question.rubricHint!.trim().isNotEmpty) ...[
          BandBadge(
            label: question.rubricHint!,
            tone: BandBadgeTone.teal,
            icon: Icons.edit_note_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        TextField(
          controller: _writingController,
          enabled: _attemptResult == null && !_isSubmitting,
          minLines: 6,
          maxLines: 12,
          onChanged: (_) => setState(() {}),
          style: textTheme.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Write your response here...',
            hintStyle: textTheme.bodyMedium?.copyWith(
              color: AppColors.textMuted,
            ),
            filled: true,
            fillColor: AppColors.cardWhite,
            contentPadding: const EdgeInsets.all(AppSpacing.lg),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.borderSubtle),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.borderSubtle),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(
                color: AppColors.primaryTeal,
                width: AppSizes.borderMedium,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.borderSubtle),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '$words words',
            style: textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
          ),
        ),
        if (_attemptResult == null) ...[
          const SizedBox(height: AppSpacing.md),
          PrimaryCtaButton(
            label: 'Submit Response',
            isLoading: _isSubmitting,
            onPressed: canSubmit
                ? () => _submitWriting(drill, question)
                : null,
          ),
        ],
      ],
    );
  }

  Widget _buildFeedbackBanner(QuestionItem question) {
    final result = _attemptResult!;
    if (question.options.isEmpty) {
      final bandScore = result.bandScore;
      return FeedbackBanner(
        title: bandScore != null
            ? 'Estimated Band ${bandScore.toStringAsFixed(1)} / 6.0'
            : 'Response Evaluated',
        reason: result.explanation,
        tone: result.isCorrect ? FeedbackTone.success : FeedbackTone.info,
      );
    }

    return FeedbackBanner(
      title: result.isCorrect ? 'Correct!' : 'Not quite right',
      reason: result.explanation,
      tone: result.isCorrect ? FeedbackTone.success : FeedbackTone.error,
    );
  }
}
