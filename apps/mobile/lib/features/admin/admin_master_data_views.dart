import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/toefl_models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

/// Master Data: Users & Kuota AI Management
class AdminUsersView extends ConsumerStatefulWidget {
  const AdminUsersView({super.key});

  @override
  ConsumerState<AdminUsersView> createState() => _AdminUsersViewState();
}

class _AdminUsersViewState extends ConsumerState<AdminUsersView> {
  String _roleFilter = 'all';
  String _search = '';
  bool _loading = true;
  String? _error;
  List<AdminUserItem> _users = const [];
  List<AdminCohortItem> _cohorts = const [];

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
        api.fetchAdminUsers(role: _roleFilter, search: _search),
        api.fetchAdminCohorts(),
      ]);
      if (!mounted) return;
      setState(() {
        _users = results[0] as List<AdminUserItem>;
        _cohorts = results[1] as List<AdminCohortItem>;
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

  Future<void> _openUserEditor({
    AdminUserItem? existing,
    String? presetRole,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final passwordCtrl = TextEditingController();
    final creditCtrl = TextEditingController(
      text: '${existing?.aiCreditsLimit ?? 25}',
    );
    String role = existing?.role ?? presetRole ?? 'student';
    String? cohortId =
        existing?.cohortId ?? (_cohorts.isNotEmpty ? _cohorts.first.id : null);
    double targetBand = existing?.targetBand ?? 5.5;
    bool resetCredits = false;
    bool obscurePassword = true;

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
                            ? (role == 'lecturer' ? 'Add Lecturer' : 'Add User')
                            : 'Edit User',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: 'Full Name'),
                        validator: (v) => (v == null || v.trim().length < 2)
                            ? 'Name must be at least 2 characters'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: emailCtrl,
                        enabled: existing == null,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) => (v == null || !v.contains('@'))
                            ? 'Enter a valid email'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: passwordCtrl,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: existing == null
                              ? 'Password (min 8 chars, blank = ToeflDemo2026!)'
                              : 'New Password (optional, min 8 chars)',
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setDialog(
                              () => obscurePassword = !obscurePassword,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v != null && v.isNotEmpty && v.length < 8) {
                            return 'Password must be at least 8 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      DropdownButtonFormField<String>(
                        value: role,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(
                            value: 'student',
                            child: Text('Student'),
                          ),
                          DropdownMenuItem(
                            value: 'lecturer',
                            child: Text('Lecturer (Dosen)'),
                          ),
                          DropdownMenuItem(value: 'admin', child: Text('Admin')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialog(() => role = v);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_cohorts.isNotEmpty)
                        DropdownButtonFormField<String>(
                          value: cohortId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Kelas / Angkatan (Cohort)',
                          ),
                          items: _cohorts
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(c.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setDialog(() => cohortId = v),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<double>(
                              value: [4.0, 4.5, 5.0, 5.5, 6.0].contains(targetBand)
                                  ? targetBand
                                  : 5.5,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Target Band',
                              ),
                              items: const [4.0, 4.5, 5.0, 5.5, 6.0]
                                  .map(
                                    (b) => DropdownMenuItem(
                                      value: b,
                                      child: Text(b.toStringAsFixed(1)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setDialog(() => targetBand = v);
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: TextFormField(
                              controller: creditCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'AI Credit Limit',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (existing != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        CheckboxListTile(
                          value: resetCredits,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reset AI Credits Used to 0'),
                          onChanged: (v) =>
                              setDialog(() => resetCredits = v ?? false),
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
    try {
      final api = ref.read(apiClientProvider);
      final limit = int.tryParse(creditCtrl.text.trim()) ?? 25;
      if (existing == null) {
        await api.createAdminUser({
          'name': nameCtrl.text.trim(),
          'email': emailCtrl.text.trim(),
          if (passwordCtrl.text.isNotEmpty) 'password': passwordCtrl.text,
          'role': role,
          'cohortId': cohortId,
          'targetBand': targetBand,
          'aiCreditLimit': limit,
        });
      } else {
        await api.updateAdminUser(existing.id, {
          'name': nameCtrl.text.trim(),
          if (passwordCtrl.text.isNotEmpty) 'password': passwordCtrl.text,
          'role': role,
          'cohortId': cohortId,
          'targetBand': targetBand,
          'aiCreditLimit': limit,
          if (resetCredits) 'resetAiCredits': true,
        });
      }
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  Future<void> _deleteUser(AdminUserItem user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Delete account "${user.name}" (${user.email})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorCoral),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).deleteAdminUser(user.id);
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
    final currentUserId = ref.watch(profileProvider).value?.id;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Users & Kuota AI',
          subtitle: '${_users.length} accounts loaded',
        ),
        if (isAdmin) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              PrimaryCtaButton(
                label: 'Add Lecturer',
                isFullWidth: false,
                variant: PrimaryCtaVariant.lime,
                leadingIcon: Icons.school_outlined,
                onPressed: () => _openUserEditor(presetRole: 'lecturer'),
              ),
              PrimaryCtaButton(
                label: 'Add User',
                isFullWidth: false,
                leadingIcon: Icons.person_add_alt_1_rounded,
                onPressed: () => _openUserEditor(),
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.md),
          const FeedbackBanner(
            title: 'Read-only access',
            reason:
                'Sign in as Admin (admin@poltekkes-tsm.ac.id) to add, edit, or delete users.',
            tone: FeedbackTone.info,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search name...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onSubmitted: (v) {
                  _search = v;
                  _load();
                },
              ),
            ),
            for (final r in const ['all', 'student', 'lecturer', 'admin'])
              ChoiceChip(
                label: Text(r.toUpperCase()),
                selected: _roleFilter == r,
                onSelected: (_) {
                  setState(() => _roleFilter = r);
                  _load();
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          FeedbackBanner(
            title: 'Failed to load users',
            reason: _error!,
            tone: FeedbackTone.error,
          )
        else if (_users.isEmpty)
          const FeedbackBanner(
            title: 'No users found',
            reason: 'Try changing the filter or add a new user.',
            tone: FeedbackTone.info,
          )
        else
          for (final u in _users) ...[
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
                    u.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${u.email} • Band ${u.currentBand.toStringAsFixed(1)}/${u.targetBand.toStringAsFixed(1)} • AI ${u.aiCreditsUsed}/${u.aiCreditsLimit}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BandBadge(
                        label: u.role.toUpperCase(),
                        tone: u.role == 'admin'
                            ? BandBadgeTone.lime
                            : u.role == 'lecturer'
                                ? BandBadgeTone.teal
                                : BandBadgeTone.neutral,
                      ),
                      if (isAdmin)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              onPressed: () => _openUserEditor(existing: u),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: AppSizes.iconSm,
                              ),
                              label: const Text('Edit'),
                            ),
                            if (u.id != currentUserId)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.errorCoral,
                                ),
                                onPressed: () => _deleteUser(u),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: AppSizes.iconSm,
                                ),
                                label: const Text('Delete'),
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

/// Master Data: Kelas / Angkatan (Cohorts) Management
class AdminCohortsView extends ConsumerStatefulWidget {
  const AdminCohortsView({super.key});

  @override
  ConsumerState<AdminCohortsView> createState() => _AdminCohortsViewState();
}

class _AdminCohortsViewState extends ConsumerState<AdminCohortsView> {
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

/// Master Data: Skala Band (1.0–6.0) & Scoring Weights
class AdminBandConfigView extends ConsumerStatefulWidget {
  const AdminBandConfigView({super.key});

  @override
  ConsumerState<AdminBandConfigView> createState() =>
      _AdminBandConfigViewState();
}

class _AdminBandConfigViewState extends ConsumerState<AdminBandConfigView> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  BandConfigModel? _config;
  final _stepCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _stepCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cfg = await ref.read(apiClientProvider).fetchBandConfig();
      if (!mounted) return;
      _stepCtrl.text = cfg.objectiveStep.toStringAsFixed(2);
      _weightCtrl.text = cfg.aiBlendWeight.toStringAsFixed(2);
      setState(() {
        _config = cfg;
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await ref.read(apiClientProvider).updateBandConfig({
        'objectiveStep': double.tryParse(_stepCtrl.text.trim()) ?? 0.1,
        'aiBlendWeight': double.tryParse(_weightCtrl.text.trim()) ?? 0.3,
      });
      if (!mounted) return;
      setState(() {
        _config = updated;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Band scoring config saved to MongoDB')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(authControllerProvider).role == 'admin';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Band & Scoring (1.0–6.0)',
          subtitle: 'Referensi level CEFR & parameter penghitungan nilai',
          trailing: isAdmin
              ? PrimaryCtaButton(
                  label: 'Save Config',
                  isFullWidth: false,
                  isLoading: _saving,
                  leadingIcon: Icons.save_rounded,
                  onPressed: _saving ? null : _save,
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          FeedbackBanner(
            title: 'Failed to load band config',
            reason: _error!,
            tone: FeedbackTone.error,
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stepCtrl,
                    enabled: isAdmin,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Objective Correct Step (+Band)',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _weightCtrl,
                    enabled: isAdmin,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'AI Speaking Blend Weight (0.0–1.0)',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final lvl in _config?.levels ?? const <BandLevelRule>[]) ...[
            MetricCard(
              title: 'Band ${lvl.band.toStringAsFixed(1)} — ${lvl.label}',
              meta: lvl.description,
              trailing: BandBadge(
                label: 'CEFR ${lvl.cefr}',
                tone: BandBadgeTone.teal,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ],
    );
  }
}
