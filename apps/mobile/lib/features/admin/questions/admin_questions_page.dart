import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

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

