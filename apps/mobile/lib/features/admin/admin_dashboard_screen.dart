import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/toefl_models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

export 'admin_master_data_views.dart';

/// Responsive shell scaffold for `/admin/*` routes.
class AdminShellScaffold extends ConsumerWidget {
  const AdminShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _goToBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: AppColors.surfaceBg,
      appBar: isWide
          ? null
          : AppBar(
              title: Row(
                children: [
                  UserAvatar(
                    imageUrl: profile?.avatarUrl,
                    name: profile?.name ?? 'Staff',
                    size: 32,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Text('TOEFL Lab'),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
              ],
            ),
      drawer: isWide
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    ListTile(
                      title: Text(
                        'Master Data & Lab',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const Divider(),
                    _SidebarTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Users',
                      selected: currentIndex == 5,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(5);
                      },
                    ),
                    _SidebarTile(
                      icon: Icons.groups_outlined,
                      label: 'Kelas / Cohorts',
                      selected: currentIndex == 6,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(6);
                      },
                    ),
                    _SidebarTile(
                      icon: Icons.tune_rounded,
                      label: 'Band & Scoring',
                      selected: currentIndex == 7,
                      onTap: () {
                        Navigator.of(context).pop();
                        _goToBranch(7);
                      },
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: currentIndex <= 5 ? currentIndex : 0,
              onDestinationSelected: _goToBranch,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  label: 'Board',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_books_outlined),
                  label: 'Quest',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bolt_rounded),
                  label: 'Drills',
                ),
                NavigationDestination(
                  icon: Icon(Icons.computer_rounded),
                  label: 'Mock',
                ),
                NavigationDestination(
                  icon: Icon(Icons.download_rounded),
                  label: 'Export',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline_rounded),
                  label: 'Users',
                ),
              ],
            ),
      body: SafeArea(
        child: Row(
          children: [
            if (isWide)
              Container(
                width: 240,
                decoration: const BoxDecoration(
                  color: AppColors.cardWhite,
                  border: Border(
                    right: BorderSide(color: AppColors.borderSubtle),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: [
                          UserAvatar(
                            imageUrl: profile?.avatarUrl,
                            name: profile?.name ?? 'Staff',
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.name ?? 'Lab & Cohort',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                BandBadge(
                                  label: (profile?.role ?? 'staff').toUpperCase(),
                                  tone: BandBadgeTone.teal,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    _SidebarTile(
                      icon: Icons.dashboard_rounded,
                      label: 'Overview',
                      selected: currentIndex == 0,
                      onTap: () => _goToBranch(0),
                    ),
                    _SidebarTile(
                      icon: Icons.library_books_rounded,
                      label: 'Question Bank',
                      selected: currentIndex == 1,
                      onTap: () => _goToBranch(1),
                    ),
                    _SidebarTile(
                      icon: Icons.bolt_rounded,
                      label: 'Drill Packs',
                      selected: currentIndex == 2,
                      onTap: () => _goToBranch(2),
                    ),
                    _SidebarTile(
                      icon: Icons.computer_rounded,
                      label: 'Full Mock Lab',
                      selected: currentIndex == 3,
                      onTap: () => _goToBranch(3),
                    ),
                    _SidebarTile(
                      icon: Icons.download_rounded,
                      label: 'Export Reports',
                      selected: currentIndex == 4,
                      onTap: () => _goToBranch(4),
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.xs,
                      ),
                      child: Text(
                        'MASTER DATA',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    _SidebarTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Users',
                      selected: currentIndex == 5,
                      onTap: () => _goToBranch(5),
                    ),
                    _SidebarTile(
                      icon: Icons.groups_outlined,
                      label: 'Kelas / Cohorts',
                      selected: currentIndex == 6,
                      onTap: () => _goToBranch(6),
                    ),
                    _SidebarTile(
                      icon: Icons.tune_rounded,
                      label: 'Band & Scoring',
                      selected: currentIndex == 7,
                      onTap: () => _goToBranch(7),
                    ),
                    const Spacer(),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.errorCoral,
                      ),
                      title: Text(
                        'Sign Out',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.errorCoral,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        profile?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                    ),
                  ],
                ),
              ),
            Expanded(child: navigationShell),
          ],
        ),
      ),
    );
  }
}

/// Route `/admin/overview`.
class AdminOverviewPage extends ConsumerWidget {
  const AdminOverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(cohortAnalyticsProvider);
    final textTheme = Theme.of(context).textTheme;
    return analyticsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FeedbackBanner(
              title: 'Failed to load cohort overview',
              reason: err.toString(),
              tone: FeedbackTone.error,
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryCtaButton(
              label: 'Retry',
              isFullWidth: false,
              onPressed: () => ref.invalidate(cohortAnalyticsProvider),
            ),
          ],
        ),
      ),
      data: (analytics) => ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          CompactHeader(
            title: 'Cohort Overview',
            subtitle: analytics.cohortName,
            trailing: PrimaryCtaButton(
              label: 'Export CSV',
              isFullWidth: false,
              leadingIcon: Icons.download_rounded,
              onPressed: () => context.go('/admin/reports'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final columns = maxWidth >= 960
                  ? 4
                  : maxWidth >= 560
                      ? 2
                      : 1;
              final cardWidth =
                  (maxWidth - (columns - 1) * AppSpacing.md) / columns;

              final cards = [
                MetricCard(
                  title: '${analytics.activeStudents}',
                  meta: 'Active Students',
                  trailing: const BandBadge(
                    label: 'Cohort',
                    tone: BandBadgeTone.teal,
                  ),
                ),
                MetricCard(
                  title: analytics.averageBand.toStringAsFixed(1),
                  meta: 'Average Band',
                  trailing: const BandBadge(
                    label: '1.0–6.0',
                    tone: BandBadgeTone.lime,
                  ),
                ),
                MetricCard(
                  title: '${analytics.targetAchievedPercent.toStringAsFixed(0)}%',
                  meta: 'Target Achieved',
                  trailing: const BandBadge(
                    label: 'On Track',
                    tone: BandBadgeTone.success,
                  ),
                ),
                MetricCard(
                  title: '${analytics.pendingAiReviews}',
                  meta: 'Pending AI Reviews',
                  trailing: const BandBadge(
                    label: 'Speaking',
                    tone: BandBadgeTone.neutral,
                  ),
                ),
              ];

              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final card in cards)
                    SizedBox(width: cardWidth, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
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
                Text('Cohort Skill Breakdown', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Reading',
                  bandScore: analytics.readingBand,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Listening',
                  bandScore: analytics.listeningBand,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Speaking',
                  bandScore: analytics.speakingBand,
                  fillColor: AppColors.accentLime,
                ),
                const SizedBox(height: AppSpacing.md),
                SkillProgressBar(
                  label: 'Writing',
                  bandScore: analytics.writingBand,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Route `/admin/questions`.
class AdminQuestionsPage extends ConsumerStatefulWidget {
  const AdminQuestionsPage({super.key});

  @override
  ConsumerState<AdminQuestionsPage> createState() => _AdminQuestionsPageState();
}

class _AdminQuestionsPageState extends ConsumerState<AdminQuestionsPage> {
  // Question Bank state
  String _sectionFilter = 'all';
  String _searchQuery = '';
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalQuestions = 0;
  bool _loadingQuestions = false;
  List<AdminQuestionItem> _questions = const [];
  String? _questionsError;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions({int? page}) async {
    final targetPage = page ?? _currentPage;
    setState(() {
      _loadingQuestions = true;
      _questionsError = null;
    });
    try {
      final res = await ref.read(apiClientProvider).fetchAdminQuestions(
            section: _sectionFilter,
            search: _searchQuery,
            page: targetPage,
            limit: 10,
          );
      if (!mounted) return;
      setState(() {
        _questions = res.items;
        _currentPage = res.page;
        _totalPages = res.totalPages;
        _totalQuestions = res.total;
        _loadingQuestions = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _questionsError = e.message;
        _loadingQuestions = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _buildQuestionBank();
  }

  Future<void> _openQuestionEditor({AdminQuestionItem? existing}) async {
    final promptCtrl = TextEditingController(text: existing?.prompt ?? '');
    final passageCtrl = TextEditingController(text: existing?.passage ?? '');
    final explanationCtrl = TextEditingController(
      text: existing?.explanation ?? '',
    );
    final subSkillCtrl = TextEditingController(
      text: existing?.subSkill ?? 'complete_the_words',
    );
    const optionIds = ['a', 'b', 'c', 'd'];
    final existingMap = <String, String>{
      for (final o in existing?.options ?? const <QuestionOption>[])
        o.id.toLowerCase(): o.label,
    };
    final optionCtrls = <String, TextEditingController>{
      for (final id in optionIds)
        id: TextEditingController(text: existingMap[id] ?? ''),
    };
    String section = existing?.section ?? 'reading';
    double band = existing?.difficultyBand ?? 4.5;
    String status = existing?.status ?? 'published';
    String correctAnswer = optionIds.contains(existing?.correctAnswer)
        ? existing!.correctAnswer!
        : 'a';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final size = MediaQuery.sizeOf(ctx);
          final dialogWidth = (size.width - AppSpacing.xl * 2).clamp(280.0, 680.0);

          return Dialog(
            insetPadding: const EdgeInsets.all(AppSpacing.lg),
            backgroundColor: AppColors.cardWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: dialogWidth,
                maxHeight: size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? 'Add Question' : 'Edit Question',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    DropdownButtonFormField<String>(
                      value: section,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Section'),
                      items: const [
                        DropdownMenuItem(value: 'reading', child: Text('Reading')),
                        DropdownMenuItem(
                          value: 'listening',
                          child: Text('Listening'),
                        ),
                        DropdownMenuItem(
                          value: 'speaking',
                          child: Text('Speaking'),
                        ),
                        DropdownMenuItem(value: 'writing', child: Text('Writing')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => section = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: subSkillCtrl,
                      minLines: 1,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(labelText: 'Sub-skill'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: promptCtrl,
                      minLines: 2,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(labelText: 'Prompt'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: passageCtrl,
                      minLines: 2,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        labelText: 'Passage / Transcript (optional)',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: explanationCtrl,
                      minLines: 2,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(labelText: 'Explanation'),
                    ),
                    if (section != 'speaking') ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Multiple Choice Options (tap letter to set correct answer)',
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final id in optionIds) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              ChoiceChip(
                                label: Text(id.toUpperCase()),
                                selected: correctAnswer == id,
                                selectedColor: AppColors.successBg,
                                onSelected: (_) {
                                  setDialogState(() => correctAnswer = id);
                                },
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: TextField(
                                  controller: optionCtrls[id],
                                  decoration: InputDecoration(
                                    labelText: 'Option ${id.toUpperCase()}',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: AppSpacing.md),
                    LayoutBuilder(
                      builder: (ctx, box) {
                        final isNarrow = box.maxWidth < 380;
                        final bandField = DropdownButtonFormField<double>(
                          value: band,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Difficulty Band',
                          ),
                          items: const [3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0]
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b,
                                  child: Text(b.toStringAsFixed(1)),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => band = v);
                          },
                        );
                        final statusField = DropdownButtonFormField<String>(
                          value: status,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Status'),
                          items: const [
                            DropdownMenuItem(
                              value: 'published',
                              child: Text('Published'),
                            ),
                            DropdownMenuItem(
                              value: 'draft',
                              child: Text('Draft'),
                            ),
                            DropdownMenuItem(
                              value: 'archived',
                              child: Text('Archived'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => status = v);
                          },
                        );

                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              bandField,
                              const SizedBox(height: AppSpacing.md),
                              statusField,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: bandField),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(child: statusField),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved != true || !mounted) return;
    final optionsPayload = section == 'speaking'
        ? const <Map<String, String>>[]
        : [
            for (final id in optionIds)
              if (optionCtrls[id]!.text.trim().isNotEmpty)
                {
                  'id': id,
                  'label': optionCtrls[id]!.text.trim(),
                },
          ];

    final payload = <String, dynamic>{
      'section': section,
      'subSkill': subSkillCtrl.text.trim(),
      'difficultyBand': band,
      'prompt': promptCtrl.text.trim(),
      'passage': passageCtrl.text.trim().isEmpty
          ? null
          : passageCtrl.text.trim(),
      'options': optionsPayload,
      'correctAnswer': section == 'speaking' ? null : correctAnswer,
      'explanation': explanationCtrl.text.trim(),
      'status': status,
    };

    for (final ctrl in optionCtrls.values) {
      ctrl.dispose();
    }
    promptCtrl.dispose();
    passageCtrl.dispose();
    explanationCtrl.dispose();
    subSkillCtrl.dispose();

    try {
      final api = ref.read(apiClientProvider);
      if (existing == null) {
        await api.createAdminQuestion(payload);
      } else {
        await api.updateAdminQuestion(existing.id, payload);
      }
      await _loadQuestions();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  Future<void> _archiveQuestion(AdminQuestionItem item) async {
    try {
      await ref.read(apiClientProvider).archiveAdminQuestion(item.id);
      await _loadQuestions();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }



  Widget _buildQuestionBank() {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    const sections = ['all', 'reading', 'listening', 'speaking', 'writing'];

    final searchField = TextField(
      decoration: InputDecoration(
        hintText: 'Search prompt or passage...',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: AppColors.cardWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      onSubmitted: (val) {
        _searchQuery = val;
        _loadQuestions(page: 1);
      },
    );

    final chips = [
      for (var i = 0; i < sections.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpacing.sm),
        ChoiceChip(
          label: Text(sections[i].toUpperCase()),
          selected: _sectionFilter == sections[i],
          onSelected: (_) {
            setState(() => _sectionFilter = sections[i]);
            _loadQuestions(page: 1);
          },
        ),
      ],
    ];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Question Bank',
          subtitle: '$_totalQuestions total questions',
          trailing: PrimaryCtaButton(
            label: 'Add Question',
            isFullWidth: false,
            leadingIcon: Icons.add_rounded,
            onPressed: () => _openQuestionEditor(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (isMobile) ...[
          SizedBox(width: double.infinity, child: searchField),
          const SizedBox(height: AppSpacing.md),
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: chips),
            ),
          ),
        ] else
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(width: 260, child: searchField),
              for (final s in sections)
                ChoiceChip(
                  label: Text(s.toUpperCase()),
                  selected: _sectionFilter == s,
                  onSelected: (_) {
                    setState(() => _sectionFilter = s);
                    _loadQuestions(page: 1);
                  },
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        if (_loadingQuestions)
          const Center(child: CircularProgressIndicator())
        else if (_questionsError != null)
          FeedbackBanner(
            title: 'Error loading questions',
            reason: _questionsError!,
            tone: FeedbackTone.error,
          )
        else if (_questions.isEmpty)
          const FeedbackBanner(
            title: 'No questions found',
            reason: 'Try changing the filter or add a new question.',
            tone: FeedbackTone.info,
          )
        else ...[
          for (final q in _questions) ...[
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
                  Text(
                    q.prompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${q.section.toUpperCase()} • ${q.subSkill} • v${q.version}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BandBadge(
                        label:
                            '${q.difficultyBand.toStringAsFixed(1)} • ${q.status}',
                        tone: q.status == 'published'
                            ? BandBadgeTone.success
                            : BandBadgeTone.neutral,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openQuestionEditor(existing: q),
                          ),
                          if (q.status != 'archived')
                            IconButton(
                              tooltip: 'Archive',
                              icon: const Icon(
                                Icons.archive_outlined,
                                color: AppColors.errorCoral,
                              ),
                              onPressed: () => _archiveQuestion(q),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_totalQuestions > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.borderSubtle),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                  ),
                  onPressed: _currentPage > 1 && !_loadingQuestions
                      ? () => _loadQuestions(page: _currentPage - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: const Text('Prev'),
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    child: Text(
                      'Page $_currentPage of $_totalPages ($_totalQuestions)',
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.borderSubtle),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                  ),
                  onPressed: _currentPage < _totalPages && !_loadingQuestions
                      ? () => _loadQuestions(page: _currentPage + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: const Text('Next'),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// Route `/admin/drills`.
class AdminDrillsPage extends ConsumerStatefulWidget {
  const AdminDrillsPage({super.key});

  @override
  ConsumerState<AdminDrillsPage> createState() => _AdminDrillsPageState();
}

class _AdminDrillsPageState extends ConsumerState<AdminDrillsPage> {
  bool _loading = false;
  List<DrillPack> _drills = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDrills();
  }

  Future<void> _loadDrills() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(apiClientProvider).fetchAdminDrills();
      if (!mounted) return;
      setState(() {
        _drills = items;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _openDrillEditor({DrillPack? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final minutesCtrl = TextEditingController(
      text: '${existing?.estimatedMinutes ?? 5}',
    );
    const validTypes = ['micro_drill', 'adaptive_warmup', 'full_mock'];
    const validSections = ['mixed', 'reading', 'listening', 'speaking', 'writing'];
    String type = validTypes.contains(existing?.type)
        ? existing!.type
        : 'micro_drill';
    String section = validSections.contains(existing?.section)
        ? existing!.section
        : 'mixed';
    bool isOfflineReady = existing?.isOfflineReady ?? true;
    String status = existing?.status == 'draft' ? 'draft' : 'published';

    final selectedIds = <String>{
      if (existing != null && existing.questionIds.isNotEmpty)
        ...existing.questionIds
      else if (existing != null && existing.questions.isNotEmpty)
        for (final q in existing.questions) q.id,
    };
    String pickerSection = 'all';

    final questionsFuture = ref
        .read(apiClientProvider)
        .fetchAdminQuestions(limit: 100);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final size = MediaQuery.sizeOf(ctx);
          final dialogWidth =
              (size.width - AppSpacing.xl * 2).clamp(280.0, 680.0);

          return Dialog(
            insetPadding: const EdgeInsets.all(AppSpacing.lg),
            backgroundColor: AppColors.cardWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: dialogWidth,
                maxHeight: size.height * 0.9,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? 'Add Drill Pack' : 'Edit Drill Pack',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      value: type,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: const [
                        DropdownMenuItem(
                          value: 'micro_drill',
                          child: Text('Micro Drill'),
                        ),
                        DropdownMenuItem(
                          value: 'adaptive_warmup',
                          child: Text('Adaptive Warmup'),
                        ),
                        DropdownMenuItem(
                          value: 'full_mock',
                          child: Text('Full Mock'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => type = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      value: section,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Section'),
                      items: const [
                        DropdownMenuItem(value: 'mixed', child: Text('Mixed')),
                        DropdownMenuItem(
                          value: 'reading',
                          child: Text('Reading'),
                        ),
                        DropdownMenuItem(
                          value: 'listening',
                          child: Text('Listening'),
                        ),
                        DropdownMenuItem(
                          value: 'speaking',
                          child: Text('Speaking'),
                        ),
                        DropdownMenuItem(
                          value: 'writing',
                          child: Text('Writing'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => section = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: minutesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Estimated Minutes',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: status,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'published',
                                child: Text('Published'),
                              ),
                              DropdownMenuItem(
                                value: 'draft',
                                child: Text('Draft'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setDialogState(() => status = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Offline Ready'),
                      value: isOfflineReady,
                      onChanged: (v) =>
                          setDialogState(() => isOfflineReady = v),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Question Picker (${selectedIds.length} selected)',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final s in [
                            'all',
                            'reading',
                            'listening',
                            'speaking',
                            'writing',
                          ]) ...[
                            if (s != 'all')
                              const SizedBox(width: AppSpacing.xs),
                            ChoiceChip(
                              label: Text(s.toUpperCase()),
                              selected: pickerSection == s,
                              onSelected: (_) =>
                                  setDialogState(() => pickerSection = s),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      height: 220,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.borderSubtle),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: FutureBuilder<
                          ({
                            List<AdminQuestionItem> items,
                            int page,
                            int total,
                            int totalPages,
                          })>(
                        future: questionsFuture,
                        builder: (ctx, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Text(
                                  'Failed to load questions',
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                ),
                              ),
                            );
                          }
                          final allQuestions =
                              snapshot.data?.items ?? const <AdminQuestionItem>[];
                          final filtered = pickerSection == 'all'
                              ? allQuestions
                              : allQuestions
                                  .where((q) => q.section == pickerSection)
                                  .toList();
                          if (filtered.isEmpty) {
                            return Center(
                              child: Text(
                                'No questions in this section',
                                style: Theme.of(ctx).textTheme.bodySmall,
                              ),
                            );
                          }
                          return ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: AppColors.borderSubtle,
                            ),
                            itemBuilder: (_, index) {
                              final q = filtered[index];
                              final checked = selectedIds.contains(q.id);
                              return CheckboxListTile(
                                dense: true,
                                value: checked,
                                title: Text(
                                  q.prompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${q.section.toUpperCase()} • ${q.subSkill} • ${q.difficultyBand.toStringAsFixed(1)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onChanged: (val) {
                                  setDialogState(() {
                                    if (val == true) {
                                      selectedIds.add(q.id);
                                    } else {
                                      selectedIds.remove(q.id);
                                    }
                                  });
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        FilledButton(
                          onPressed: () {
                            if (titleCtrl.text.trim().isEmpty) return;
                            Navigator.of(ctx).pop(true);
                          },
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    final title = titleCtrl.text.trim();
    final minutes = int.tryParse(minutesCtrl.text.trim()) ?? 5;
    titleCtrl.dispose();
    minutesCtrl.dispose();

    if (saved != true || !mounted || title.isEmpty) return;

    final payload = <String, dynamic>{
      'title': title,
      'type': type,
      'section': section,
      'estimatedMinutes': minutes,
      'isOfflineReady': isOfflineReady,
      'status': status,
      'questionIds': selectedIds.toList(),
    };

    try {
      final api = ref.read(apiClientProvider);
      if (existing == null) {
        await api.createAdminDrill(payload);
      } else {
        await api.updateAdminDrill(existing.id, payload);
      }
      ref.invalidate(drillsProvider);
      await _loadDrills();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorCoral,
        ),
      );
    }
  }

  Future<void> _archiveDrill(DrillPack drill) async {
    try {
      await ref.read(apiClientProvider).archiveAdminDrill(drill.id);
      ref.invalidate(drillsProvider);
      await _loadDrills();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorCoral,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final publishedCount =
        _drills.where((d) => d.status == 'published').length;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Drill Packs',
          subtitle: '${_drills.length} total • $publishedCount published',
          trailing: PrimaryCtaButton(
            label: 'Add Drill Pack',
            isFullWidth: false,
            leadingIcon: Icons.add_rounded,
            onPressed: () => _openDrillEditor(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          FeedbackBanner(
            title: 'Error loading drill packs',
            reason: _error!,
            tone: FeedbackTone.error,
          )
        else if (_drills.isEmpty)
          const FeedbackBanner(
            title: 'No drill packs found',
            reason: 'Create a drill pack to assign curated questions.',
            tone: FeedbackTone.info,
          )
        else
          for (final d in _drills) ...[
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
                  Text(
                    d.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${d.section.toUpperCase()} • ${d.type} • ${d.estimatedMinutes} min • ${d.questionCount} Qs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BandBadge(
                        label: d.status,
                        tone: d.status == 'published'
                            ? BandBadgeTone.success
                            : BandBadgeTone.neutral,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openDrillEditor(existing: d),
                          ),
                          if (d.status != 'archived')
                            IconButton(
                              tooltip: 'Archive',
                              icon: const Icon(
                                Icons.archive_outlined,
                                color: AppColors.errorCoral,
                              ),
                              onPressed: () => _archiveDrill(d),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

/// Route `/admin/mock-lab`.
class AdminMockLabPage extends ConsumerStatefulWidget {
  const AdminMockLabPage({super.key});

  @override
  ConsumerState<AdminMockLabPage> createState() => _AdminMockLabPageState();
}

class _AdminMockLabPageState extends ConsumerState<AdminMockLabPage> {
  final _handoffController = TextEditingController();
  bool _claimingHandoff = false;
  String? _handoffError;

  @override
  void dispose() {
    _handoffController.dispose();
    super.dispose();
  }

  Future<void> _claimHandoff() async {
    final code = _handoffController.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _claimingHandoff = true;
      _handoffError = null;
    });
    try {
      final session = await ref.read(apiClientProvider).claimLabHandoff(code);
      if (!mounted) return;
      setState(() => _claimingHandoff = false);
      context.push('/drills/${session.drillId}');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _handoffError = e.message;
        _claimingHandoff = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        const CompactHeader(
          title: 'Full Mock Lab',
          subtitle: 'Claim a 6-character handoff code from Mobile',
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: AppShadows.subtleCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _handoffController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Session Handoff Code',
                  hintText: 'e.g. 482910',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              ),
              if (_handoffError != null) ...[
                const SizedBox(height: AppSpacing.md),
                FeedbackBanner(
                  title: 'Handoff failed',
                  reason: _handoffError!,
                  tone: FeedbackTone.error,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryCtaButton(
                label: 'Claim & Start Full Mock',
                isLoading: _claimingHandoff,
                leadingIcon: Icons.play_arrow_rounded,
                onPressed: _claimingHandoff ? null : _claimHandoff,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Route `/admin/reports`.
class AdminReportsPage extends ConsumerStatefulWidget {
  const AdminReportsPage({super.key});

  @override
  ConsumerState<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends ConsumerState<AdminReportsPage> {
  bool _exporting = false;
  String? _csvPreview;
  List<_StudentReportRow> _reportRows = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted || _csvPreview != null || _exporting) return;
      final cohortId =
          ref.read(cohortAnalyticsProvider).value?.cohortId ??
          '6650a1b2c3d4e5f600000010';
      _exportCsv(cohortId, copyToClipboard: false);
    });
  }

  Future<void> _exportCsv(String cohortId, {bool copyToClipboard = true}) async {
    setState(() => _exporting = true);
    try {
      final csv = await ref.read(apiClientProvider).exportCohortCsv(cohortId);
      final parsedRows = _parseCohortCsv(csv);
      if (!mounted) return;
      setState(() {
        _csvPreview = csv;
        _reportRows = parsedRows;
        _exporting = false;
      });
      if (copyToClipboard) {
        await Clipboard.setData(ClipboardData(text: csv));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('toefl-cohort-report.csv copied to clipboard'),
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  List<_StudentReportRow> _parseCohortCsv(String csv) {
    final lines = csv
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.length <= 1) return const [];
    final rows = <_StudentReportRow>[];
    for (var i = 1; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (cols.length < 9) continue;
      rows.add(
        _StudentReportRow(
          studentId: cols[0],
          name: cols[1],
          email: cols[2],
          cohortName: cols[3],
          currentBand: double.tryParse(cols[4]) ?? 0.0,
          targetBand: double.tryParse(cols[5]) ?? 0.0,
          attemptCount: int.tryParse(cols[6]) ?? 0,
          aiCreditsUsed: int.tryParse(cols[7]) ?? 0,
          aiCreditsLimit: int.tryParse(cols[8]) ?? 25,
        ),
      );
    }
    return rows;
  }

  List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(current.toString());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    result.add(current.toString());
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final analyticsAsync = ref.watch(cohortAnalyticsProvider);
    final analytics = analyticsAsync.value;
    final cohortId = analytics?.cohortId ?? '6650a1b2c3d4e5f600000010';
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Reports & Final Scores',
          subtitle: analytics?.cohortName ?? 'Cohort Evaluation',
          trailing: PrimaryCtaButton(
            label: 'Export CSV',
            isFullWidth: false,
            isLoading: _exporting,
            leadingIcon: Icons.download_rounded,
            onPressed: () => _exportCsv(cohortId),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (analytics != null)
          LayoutBuilder(
            builder: (context, constraints) {
              final isTwoCol = constraints.maxWidth >= 760;
              final cardWidth = isTwoCol
                  ? (constraints.maxWidth - AppSpacing.md) / 2
                  : constraints.maxWidth;

              final trendCard = Container(
                width: cardWidth,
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
                        Text('7-Day Band Trend', style: textTheme.titleMedium),
                        BandBadge(
                          label: 'Avg ${analytics.averageBand.toStringAsFixed(1)}',
                          tone: BandBadgeTone.teal,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: analytics.bandTrend.isEmpty
                          ? Center(
                              child: Text(
                                'No trend data available yet.',
                                style: textTheme.bodySmall,
                              ),
                            )
                          : CustomPaint(
                              painter: _ReportTrendPainter(
                                points: analytics.bandTrend,
                              ),
                            ),
                    ),
                  ],
                ),
              );

              final skillCard = Container(
                width: cardWidth,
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
                    Text('Skill Score Breakdown', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.md),
                    SkillProgressBar(
                      label: 'Reading',
                      bandScore: analytics.readingBand,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Listening',
                      bandScore: analytics.listeningBand,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Speaking',
                      bandScore: analytics.speakingBand,
                      fillColor: AppColors.accentLime,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Writing',
                      bandScore: analytics.writingBand,
                    ),
                  ],
                ),
              );

              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [trendCard, skillCard],
              );
            },
          ),
        const SizedBox(height: AppSpacing.xl),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: AppShadows.subtleCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Final Student Scores', style: textTheme.titleMedium),
                  if (_csvPreview != null)
                    TextButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(
                          ClipboardData(text: _csvPreview!),
                        );
                        if (!mounted) return;
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('CSV copied to clipboard'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: AppSizes.iconSm),
                      label: const Text('Copy CSV'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_exporting && _reportRows.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_reportRows.isEmpty)
                const FeedbackBanner(
                  title: 'No student rows loaded',
                  reason: 'Click Export CSV to load and copy cohort scores.',
                  tone: FeedbackTone.info,
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Student')),
                      DataColumn(label: Text('Current Band'), numeric: true),
                      DataColumn(label: Text('Target Band'), numeric: true),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Attempts'), numeric: true),
                      DataColumn(label: Text('AI Credits')),
                    ],
                    rows: _reportRows.map((row) {
                      final achieved = row.currentBand >= row.targetBand;
                      return DataRow(
                        cells: [
                          DataCell(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  row.name,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  row.email,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Text(
                              row.currentBand.toStringAsFixed(1),
                              style: textTheme.titleSmall,
                            ),
                          ),
                          DataCell(Text(row.targetBand.toStringAsFixed(1))),
                          DataCell(
                            BandBadge(
                              label: achieved ? 'Target Met' : 'In Progress',
                              tone: achieved
                                  ? BandBadgeTone.success
                                  : BandBadgeTone.lime,
                            ),
                          ),
                          DataCell(Text('${row.attemptCount}')),
                          DataCell(
                            Text('${row.aiCreditsUsed}/${row.aiCreditsLimit}'),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudentReportRow {
  const _StudentReportRow({
    required this.studentId,
    required this.name,
    required this.email,
    required this.cohortName,
    required this.currentBand,
    required this.targetBand,
    required this.attemptCount,
    required this.aiCreditsUsed,
    required this.aiCreditsLimit,
  });

  final String studentId;
  final String name;
  final String email;
  final String cohortName;
  final double currentBand;
  final double targetBand;
  final int attemptCount;
  final int aiCreditsUsed;
  final int aiCreditsLimit;
}

class _ReportTrendPainter extends CustomPainter {
  _ReportTrendPainter({required this.points});

  final List<BandTrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const double maxBand = 6.0;
    const double minBand = 1.0;

    final gridPaint = Paint()
      ..color = AppColors.borderSubtle
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final linePaint = Paint()
      ..color = AppColors.primaryTeal
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()..color = AppColors.accentLime;
    final path = Path();
    final stepX =
        points.length > 1 ? size.width / (points.length - 1) : size.width;

    for (var i = 0; i < points.length; i++) {
      final x = points.length > 1 ? stepX * i : size.width / 2;
      final normalized =
          ((points[i].averageBand - minBand) / (maxBand - minBand))
              .clamp(0.0, 1.0);
      final y = size.height - (normalized * (size.height - 16)) - 8;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4.5, dotPaint);
    }

    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _ReportTrendPainter oldDelegate) =>
      oldDelegate.points != points;
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? AppColors.primaryTealDark : AppColors.textMuted,
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: selected ? AppColors.primaryTealDark : AppColors.textPrimary,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: selected,
      selectedTileColor: AppColors.primaryTealSoft,
      onTap: onTap,
    );
  }
}

/// Route `/admin/users`.
class AdminUsersPage extends ConsumerStatefulWidget {
  const AdminUsersPage({super.key});

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  bool _loading = true;
  String? _error;
  List<AdminUserItem> _users = const [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await ref.read(apiClientProvider).fetchAdminUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _openInviteDialog() async {
    final formKey = GlobalKey<FormState>();
    final emailCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String selectedRole = 'student';

    final invited = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: AppColors.cardWhite,
          title: const Text('Invite User'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Google Email',
                    hintText: 'user@gmail.com',
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty || !value.contains('@')) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Name (Optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'student', child: Text('Student')),
                    DropdownMenuItem(
                      value: 'lecturer',
                      child: Text('Lecturer'),
                    ),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setDialog(() => selectedRole = v);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Send Invite'),
            ),
          ],
        ),
      ),
    );

    if (invited != true || !mounted) return;

    try {
      await ref.read(apiClientProvider).inviteAdminUser(
            email: emailCtrl.text.trim(),
            role: selectedRole,
            name: nameCtrl.text.trim().isEmpty ? null : nameCtrl.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User invited successfully'),
          backgroundColor: AppColors.successEmerald,
        ),
      );
      await _loadUsers();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorCoral,
        ),
      );
    }
  } 

  Future<void> _changeRole(AdminUserItem user, String nextRole) async {
    if (user.role == nextRole) return;
    try {
      await ref.read(apiClientProvider).updateAdminUserRole(
            userId: user.id,
            role: nextRole,
          );
      if (!mounted) return;
      await _loadUsers();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorCoral,
        ),
      );
    }
  }

  BandBadgeTone _roleTone(String role) {
    switch (role) {
      case 'admin':
        return BandBadgeTone.lime;
      case 'lecturer':
        return BandBadgeTone.teal;
      default:
        return BandBadgeTone.neutral;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currentRole = ref.watch(profileProvider).value?.role ??
        ref.watch(authControllerProvider).role;
    final isAdmin = currentRole == 'admin';

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Users',
          subtitle: '${_users.length} accounts',
          trailing: isAdmin
              ? PrimaryCtaButton(
                  label: 'Invite User',
                  isFullWidth: false,
                  leadingIcon: Icons.person_add_alt_1_rounded,
                  onPressed: _openInviteDialog,
                )
              : const BandBadge(
                  label: 'Read-only',
                  tone: BandBadgeTone.neutral,
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          Column(
            children: [
              FeedbackBanner(
                title: 'Failed to load users',
                reason: _error!,
                tone: FeedbackTone.error,
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryCtaButton(
                label: 'Retry',
                isFullWidth: false,
                onPressed: _loadUsers,
              ),
            ],
          )
        else if (_users.isEmpty)
          const FeedbackBanner(
            title: 'No users found',
            reason: 'Invite a Google user to get started.',
            tone: FeedbackTone.info,
          )
        else
          for (final user in _users) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.borderSubtle),
                boxShadow: AppShadows.subtleCard,
              ),
              child: Row(
                children: [
                  UserAvatar(
                    imageUrl: user.avatarUrl,
                    name: user.name.isNotEmpty ? user.name : user.email,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name.isNotEmpty ? user.name : user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            BandBadge(
                              label: user.authStatus.toLowerCase() == 'invited'
                                  ? 'Invited'
                                  : 'Active',
                              tone: user.authStatus.toLowerCase() == 'invited'
                                  ? BandBadgeTone.warning
                                  : BandBadgeTone.teal,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (isAdmin) ...[
                    const SizedBox(width: AppSpacing.sm),
                    DropdownButton<String>(
                      value: const ['student', 'lecturer', 'admin']
                              .contains(user.role)
                          ? user.role
                          : 'student',
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: 'student',
                          child: Text('Student'),
                        ),
                        DropdownMenuItem(
                          value: 'lecturer',
                          child: Text('Lecturer'),
                        ),
                        DropdownMenuItem(
                          value: 'admin',
                          child: Text('Admin'),
                        ),
                      ],
                      onChanged: (next) {
                        if (next != null) {
                          _changeRole(user, next);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}
