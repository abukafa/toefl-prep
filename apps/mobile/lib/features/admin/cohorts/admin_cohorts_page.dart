import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

/// Master Data: Kelas / Angkatan (Cohorts) Management
class AdminCohortsPage extends ConsumerStatefulWidget {
  const AdminCohortsPage({super.key});

  @override
  ConsumerState<AdminCohortsPage> createState() => _AdminCohortsPageState();
}

class _AdminCohortsPageState extends ConsumerState<AdminCohortsPage> {
  bool _loading = true;
  String? _error;
  List<AdminCohortItem> _cohorts = const [];
  List<AdminUserItem> _lecturers = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.fetchAdminCohorts(),
        api.fetchAdminUsers(role: 'lecturer'),
      ]);
      if (!mounted) return;
      setState(() {
        _cohorts = results[0] as List<AdminCohortItem>;
        _lecturers = results[1] as List<AdminUserItem>;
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

  Future<void> _openCohortEditor({AdminCohortItem? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final instCtrl = TextEditingController(
      text: existing?.institution ?? 'UPT Bahasa Poltekkes Tasikmalaya',
    );
    final semCtrl = TextEditingController(
      text: existing?.semester ?? '2026/2027-1',
    );
    final seatCtrl = TextEditingController(
      text: '${existing?.seatLimit ?? 50}',
    );
    final creditCtrl = TextEditingController(
      text: '${existing?.defaultAiCreditLimit ?? 25}',
    );
    String status = existing?.status ?? 'active';
    final selectedLecturers = Set<String>.from(
      existing?.lecturerIds ?? const <String>[],
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final size = MediaQuery.sizeOf(ctx);
          final width = (size.width - AppSpacing.xl * 2).clamp(280.0, 520.0);
          return Dialog(
            insetPadding: const EdgeInsets.all(AppSpacing.lg),
            backgroundColor: AppColors.cardWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: width,
                maxHeight: size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        existing == null
                            ? 'Add Kelas / Cohort'
                            : 'Edit Kelas / Cohort',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama Kelas / Cohort',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Cohort name is required'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: instCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Institution',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: semCtrl,
                        decoration: const InputDecoration(labelText: 'Semester'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: seatCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Seat Limit',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: TextFormField(
                              controller: creditCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Default AI Credits',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      DropdownButtonFormField<String>(
                        value: status,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(
                            value: 'active',
                            child: Text('Active'),
                          ),
                          DropdownMenuItem(
                            value: 'archived',
                            child: Text('Archived'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialog(() => status = v);
                        },
                      ),
                      if (_lecturers.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Dosen Pengampu (Lecturers)',
                          style: Theme.of(ctx).textTheme.labelMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: _lecturers.map((lec) {
                            final isSelected = selectedLecturers.contains(lec.id);
                            return FilterChip(
                              label: Text(lec.name),
                              selected: isSelected,
                              onSelected: (val) => setDialog(() {
                                if (val) {
                                  selectedLecturers.add(lec.id);
                                } else {
                                  selectedLecturers.remove(lec.id);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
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
                              if (formKey.currentState?.validate() ?? false) {
                                Navigator.of(ctx).pop(true);
                              }
                            },
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved != true || !mounted) return;
    final payload = {
      'name': nameCtrl.text.trim(),
      'institution': instCtrl.text.trim(),
      'semester': semCtrl.text.trim(),
      'lecturerIds': selectedLecturers.toList(),
      'seatLimit': int.tryParse(seatCtrl.text.trim()) ?? 50,
      'defaultAiCreditLimit': int.tryParse(creditCtrl.text.trim()) ?? 25,
      'status': status,
    };
    try {
      final api = ref.read(apiClientProvider);
      if (existing == null) {
        await api.createAdminCohort(payload);
      } else {
        await api.updateAdminCohort(existing.id, payload);
      }
      ref.invalidate(publicCohortsProvider);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  Future<void> _archiveCohort(AdminCohortItem cohort) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Cohort'),
        content: Text('Archive "${cohort.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorCoral),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).archiveAdminCohort(cohort.id);
      ref.invalidate(publicCohortsProvider);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(profileProvider).value?.role ??
        ref.watch(authControllerProvider).role;
    final isAdmin = role == 'admin';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Kelas / Cohorts',
          subtitle: '${_cohorts.length} cohorts configured',
          trailing: isAdmin
              ? PrimaryCtaButton(
                  label: 'Add Cohort',
                  isFullWidth: false,
                  leadingIcon: Icons.add_rounded,
                  onPressed: () => _openCohortEditor(),
                )
              : null,
        ),
        if (!isAdmin) ...[
          const SizedBox(height: AppSpacing.md),
          const FeedbackBanner(
            title: 'Read-only access',
            reason:
                'Sign in as Admin (admin@poltekkes-tsm.ac.id) to add, edit, or archive cohorts.',
            tone: FeedbackTone.info,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          FeedbackBanner(
            title: 'Failed to load cohorts',
            reason: _error!,
            tone: FeedbackTone.error,
          )
        else
          for (final c in _cohorts) ...[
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
                    c.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${c.institution} • ${c.semester} • ${c.enrolledCount}/${c.seatLimit} seats • AI ${c.defaultAiCreditLimit} • ${c.lecturerIds.length} lecturer(s)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BandBadge(
                        label: c.status.toUpperCase(),
                        tone: c.status == 'active'
                            ? BandBadgeTone.success
                            : BandBadgeTone.neutral,
                      ),
                      if (isAdmin)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              onPressed: () => _openCohortEditor(existing: c),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: AppSizes.iconSm,
                              ),
                              label: const Text('Edit'),
                            ),
                            if (c.status != 'archived')
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.errorCoral,
                                ),
                                onPressed: () => _archiveCohort(c),
                                icon: const Icon(
                                  Icons.archive_outlined,
                                  size: AppSizes.iconSm,
                                ),
                                label: const Text('Archive'),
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
