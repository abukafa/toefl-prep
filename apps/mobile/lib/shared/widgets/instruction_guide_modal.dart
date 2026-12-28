import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'band_badge.dart';
import 'primary_cta_button.dart';

/// Compact pill button to open the interactive Instruction & Band Guide modal.
class InstructionButton extends StatelessWidget {
  const InstructionButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardWhite,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onPressed ?? () => showInstructionGuideModal(context),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs + 2,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: AppSizes.iconSm,
                color: AppColors.primaryTealDark,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Instruction',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.primaryTealDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens an interactive bottom-sheet modal explaining the app, Band 1.0–6.0
/// scoring scheme, and concise instructions for each TOEFL section.
Future<void> showInstructionGuideModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _InstructionGuideSheet(),
  );
}

class _InstructionGuideSheet extends StatefulWidget {
  const _InstructionGuideSheet();

  @override
  State<_InstructionGuideSheet> createState() => _InstructionGuideSheetState();
}

class _InstructionGuideSheetState extends State<_InstructionGuideSheet> {
  int _selectedTab = 0;

  static const _tabs = [
    ('Overview', Icons.auto_awesome_rounded),
    ('Band & Scoring', Icons.analytics_rounded),
    ('How to Answer', Icons.quiz_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surfaceBg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadius.lg),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTealSoft,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        color: AppColors.primaryTealDark,
                        size: AppSizes.iconMd,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('TOEFL Guide', style: textTheme.titleLarge),
                          Text(
                            'App overview and instructions',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  children: [
                    for (var i = 0; i < _tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _TabPill(
                          label: _tabs[i].$1,
                          icon: _tabs[i].$2,
                          selected: _selectedTab == i,
                          onTap: () => setState(() => _selectedTab = i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  children: [
                    if (_selectedTab == 0) ..._buildOverviewTab(textTheme),
                    if (_selectedTab == 1) ..._buildBandScoringTab(textTheme),
                    if (_selectedTab == 2) ..._buildHowToAnswerTab(textTheme),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: PrimaryCtaButton(
                  label: 'Got It, Let’s Practice',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildOverviewTab(TextTheme textTheme) {
    return [
      _GuideCard(
        title: 'About TOEFL App',
        badge: const BandBadge(label: 'Band 1.0–6.0', tone: BandBadgeTone.teal),
        body:
            'A focused TOEFL diagnostic and daily micro-drill platform aligned with adaptive standard Practice in 3–7 minute sessions on mobile or sync to a desktop lab.',
      ),
      const SizedBox(height: AppSpacing.md),
      const _GuideStepRow(
        icon: Icons.bolt_rounded,
        title: 'Adaptive Micro-Drills',
        detail: 'Short targeted sets for Reading, Listening, and Writing.',
      ),
      const SizedBox(height: AppSpacing.sm),
      const _GuideStepRow(
        icon: Icons.mic_rounded,
        title: 'AI Speaking & Writing Diagnostics',
        detail: 'Instant Band 1.0–6.0 scoring with actionable feedback.',
      ),
      const SizedBox(height: AppSpacing.sm),
      const _GuideStepRow(
        icon: Icons.sync_rounded,
        title: 'Lab Sync & Semi-Offline Mode',
        detail: 'Download drill packs offline or handoff sessions via 6-digit code.',
      ),
    ];
  }

  List<Widget> _buildBandScoringTab(TextTheme textTheme) {
    return [
      _GuideCard(
        title: 'Band Scheme (1.0 – 6.0)',
        badge: const BandBadge(label: 'CEFR Aligned', tone: BandBadgeTone.lime),
        body: 'Your Current Band tracks readiness toward your Target Band.',
      ),
      const SizedBox(height: AppSpacing.md),
      const _BandTierTile(
        band: '5,9 - 6.0',
        level: 'Mastery',
        detail: 'Full academic fluency, precision, and coherence.',
        tone: BandBadgeTone.success,
      ),
      const SizedBox(height: AppSpacing.sm),
      const _BandTierTile(
        band: '5.0 – 5.5',
        level: 'Advanced',
        detail: 'Strong academic comprehension with minor slips.',
        tone: BandBadgeTone.lime,
      ),
      const SizedBox(height: AppSpacing.sm),
      const _BandTierTile(
        band: '4.0 – 4.5',
        level: 'Proficient',
        detail: 'Campus readiness benchmark; clear main ideas.',
        tone: BandBadgeTone.teal,
      ),
      const SizedBox(height: AppSpacing.sm),
      const _BandTierTile(
        band: '1.0 – 3.5',
        level: 'Developing',
        detail: 'Building core vocabulary, grammar, and listening accuracy.',
        tone: BandBadgeTone.neutral,
      ),
      const SizedBox(height: AppSpacing.lg),
      Text('How Your Score Updates', style: textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      const _GuideStepRow(
        icon: Icons.check_circle_outline_rounded,
        title: 'Objective Drills (Reading / Listening)',
        detail: 'Each correct answer raises Current Band by +0.1 (up to 6.0).',
      ),
      const SizedBox(height: AppSpacing.sm),
      const _GuideStepRow(
        icon: Icons.graphic_eq_rounded,
        title: 'AI Speaking (1 Credit / Submit)',
        detail:
            'Evaluates Pronunciation %, Coherence, Lexical Resource & Fillers. Updates Band via (Current × 0.7) + (AI Band × 0.3).',
      ),
      const SizedBox(height: AppSpacing.sm),
      const _GuideStepRow(
        icon: Icons.edit_note_rounded,
        title: 'Writing Free-Text (Email / Essay)',
        detail:
            'Evaluates task completion, polite register, and coherence on the 1.0–6.0 rubric.',
      ),
    ];
  }

  List<Widget> _buildHowToAnswerTab(TextTheme textTheme) {
    return const [
      _GuideStepRow(
        icon: Icons.menu_book_rounded,
        title: '1. Reading (Complete the Words)',
        detail:
            'Read the short academic passage, pick the best option (A–D), and check the instant explanation.',
      ),
      SizedBox(height: AppSpacing.sm),
      _GuideStepRow(
        icon: Icons.headphones_rounded,
        title: '2. Listening (Lecture Snippets)',
        detail:
            'Tap Play on the waveform player, listen carefully, and answer. Use the fallback transcript if offline.',
      ),
      SizedBox(height: AppSpacing.sm),
      _GuideStepRow(
        icon: Icons.mic_rounded,
        title: '3. Speaking (60-Second Response)',
        detail:
            'Read the prompt, tap Start Recording, speak clearly for up to 60s, then tap Stop to view your AI Diagnostic Sheet.',
      ),
      SizedBox(height: AppSpacing.sm),
      _GuideStepRow(
        icon: Icons.edit_rounded,
        title: '4. Writing (Sentence & Email)',
        detail:
            'For Sentence Building, choose the best option. For Email tasks, write a complete response following the rubric badge.',
      ),
    ];
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryTeal : AppColors.cardWhite,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: selected ? AppColors.primaryTeal : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: AppSizes.iconSm,
                color: selected ? AppColors.cardWhite : AppColors.textMuted,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? AppColors.cardWhite : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.title,
    required this.badge,
    required this.body,
  });

  final String title;
  final Widget badge;
  final String body;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(title, style: textTheme.titleMedium)),
              badge,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(body, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _GuideStepRow extends StatelessWidget {
  const _GuideStepRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryTealSoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              icon,
              size: AppSizes.iconMd,
              color: AppColors.primaryTealDark,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(detail, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BandTierTile extends StatelessWidget {
  const _BandTierTile({
    required this.band,
    required this.level,
    required this.detail,
    required this.tone,
  });

  final String band;
  final String level;
  final String detail;
  final BandBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          BandBadge(label: band, tone: tone),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(level, style: textTheme.titleSmall),
                Text(detail, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
