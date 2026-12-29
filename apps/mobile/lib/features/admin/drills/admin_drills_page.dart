import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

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

