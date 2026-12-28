import 'dart:async';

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

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isCompleted) return;
      setState(() => _elapsedSeconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  Future<void> _nextQuestion(DrillPack drill) async {
    if (_currentIndex + 1 < drill.questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOptionId = null;
        _attemptResult = null;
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
          error: (_, __) => const Center(child: Text('Failed to load drill')),
          data: (drill) {
            if (drill.questions.isEmpty) {
              return const Center(child: Text('No questions in this drill.'));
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
                      for (var i = 0; i < question.options.length; i++) ...[
                        _buildOptionTile(drill, question, i),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (_attemptResult != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        FeedbackBanner(
                          title: _attemptResult!.isCorrect
                              ? 'Correct!'
                              : 'Not quite right',
                          reason: _attemptResult!.explanation,
                          tone: _attemptResult!.isCorrect
                              ? FeedbackTone.success
                              : FeedbackTone.error,
                        ),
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
}
