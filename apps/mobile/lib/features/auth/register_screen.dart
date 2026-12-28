import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/toefl_models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _selectedCohortId;
  double _targetBand = 5.5;
  bool _voiceRetention = true;
  bool _campusAnalytics = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit(List<PublicCohortOption> cohorts) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cohortId = _selectedCohortId ??
        (cohorts.isNotEmpty ? cohorts.first.id : null);
    if (cohortId == null || cohortId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an active cohort first.'),
          backgroundColor: AppColors.errorCoral,
        ),
      );
      return;
    }

    await ref.read(authControllerProvider.notifier).register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          cohortId: cohortId,
          targetBand: _targetBand,
          voiceRetention: _voiceRetention,
          campusAnalytics: _campusAnalytics,
        );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final cohortsAsync = ref.watch(publicCohortsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.surfaceBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primaryTealSoft,
              AppColors.surfaceBg,
              AppColors.surfaceBg,
            ],
            stops: [0.0, 0.28, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.borderSubtle),
                    boxShadow: AppShadows.subtleCard,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.center,
                              heightFactor: 0.36,
                              child: Image.asset(
                                'assets/images/logo.png',
                                width: 280,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Divider(color: AppColors.borderSubtle, height: 1),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Create Account', style: textTheme.titleLarge),
                            const BandBadge(
                              label: 'Student',
                              tone: BandBadgeTone.teal,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (authState.errorMessage != null) ...[
                          FeedbackBanner(
                            tone: FeedbackTone.error,
                            title: 'Registration failed',
                            reason: authState.errorMessage!,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            hintText: 'e.g. Alya Putri',
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              color: AppColors.primaryTealDark,
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().length < 2) {
                              return 'Name must be at least 2 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Poltekkes Email',
                            hintText: 'nama@poltekkes-tsm.ac.id',
                            prefixIcon: Icon(
                              Icons.email_outlined,
                              color: AppColors.primaryTealDark,
                            ),
                          ),
                          validator: (v) {
                            final email = (v ?? '').trim().toLowerCase();
                            final parts = email.split('@');
                            final valid = parts.length == 2 &&
                                parts[0].isNotEmpty &&
                                parts[1].contains('.');
                            if (!valid || !parts[1].contains('poltekkes')) {
                              return 'Email domain must contain "poltekkes"';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        cohortsAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                            child: LinearProgressIndicator(),
                          ),
                          error: (err, _) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FeedbackBanner(
                                title: 'Unable to load cohorts',
                                reason: err.toString(),
                                tone: FeedbackTone.error,
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      ref.invalidate(publicCohortsProvider),
                                  child: const Text('Retry'),
                                ),
                              ),
                            ],
                          ),
                          data: (cohorts) {
                            if (cohorts.isEmpty) {
                              return const FeedbackBanner(
                                title: 'No active cohorts',
                                reason: 'Ask your UPT Bahasa admin to activate a class.',
                                tone: FeedbackTone.warning,
                              );
                            }
                            final selected = _selectedCohortId ?? cohorts.first.id;
                            return DropdownButtonFormField<String>(
                              value: selected,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Cohort / Class',
                                prefixIcon: Icon(
                                  Icons.groups_outlined,
                                  color: AppColors.primaryTealDark,
                                ),
                              ),
                              items: cohorts
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.id,
                                      enabled: c.availableSeats > 0,
                                      child: Text(
                                        '${c.name} (${c.availableSeats} seats left)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) =>
                                  setState(() => _selectedCohortId = val),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<double>(
                          value: _targetBand,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Target Band',
                            prefixIcon: Icon(
                              Icons.flag_outlined,
                              color: AppColors.primaryTealDark,
                            ),
                          ),
                          items: const [4.0, 4.5, 5.0, 5.5, 6.0]
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b,
                                  child: Text('Band ${b.toStringAsFixed(1)}'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _targetBand = val);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.primaryTealDark,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.length < 8) {
                              return 'Password must be at least 8 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirm,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.primaryTealDark,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirm
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v != _passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        CheckboxListTile(
                          value: _voiceRetention,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: AppColors.primaryTeal,
                          title: Text(
                            'Allow AI speaking voice diagnostics retention',
                            style: textTheme.bodySmall,
                          ),
                          onChanged: (val) =>
                              setState(() => _voiceRetention = val ?? true),
                        ),
                        CheckboxListTile(
                          value: _campusAnalytics,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: AppColors.primaryTeal,
                          title: Text(
                            'Share learning progress with UPT Bahasa cohort analytics',
                            style: textTheme.bodySmall,
                          ),
                          onChanged: (val) =>
                              setState(() => _campusAnalytics = val ?? true),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        PrimaryCtaButton(
                          label: 'Create Account',
                          isLoading: authState.isLoading,
                          leadingIcon: Icons.person_add_alt_1_rounded,
                          onPressed: authState.isLoading
                              ? null
                              : () => _submit(cohortsAsync.value ?? const []),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Center(
                          child: TextButton(
                            onPressed: () => context.go('/login'),
                            child: const Text('Already have an account? Sign In'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
