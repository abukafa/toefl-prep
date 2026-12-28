import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  Future<void> _openSemangkamedia() async {
    final uri = Uri.parse('https://semangkamedia.github.io');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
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
            stops: [0.0, 0.32, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.borderSubtle),
                    boxShadow: AppShadows.subtleCard,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Image.asset(
                              'assets/images/logo_icon.png',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TOEFL Adaptive Prep',
                                  style: textTheme.titleMedium,
                                ),
                                Text(
                                  'Poltekkes Tasikmalaya',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Divider(color: AppColors.borderSubtle, height: 1),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Sign In', style: textTheme.titleLarge),
                          const BandBadge(
                            label: 'Band 1.0–6.0',
                            tone: BandBadgeTone.lime,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Use Google account.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (authState.errorMessage != null) ...[
                        FeedbackBanner(
                          tone: FeedbackTone.error,
                          title: 'Sign in failed',
                          reason: authState.errorMessage!,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      PrimaryCtaButton(
                        label: 'Continue with Google',
                        isLoading: authState.isLoading,
                        leadingIcon: Icons.login_rounded,
                        onPressed: authState.isLoading
                            ? null
                            : () => ref
                                .read(authControllerProvider.notifier)
                                .signInWithGoogle(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Center(
                        child: InkWell(
                          onTap: _openSemangkamedia,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            child: Text.rich(
                              TextSpan(
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: AppFontSizes.xs,
                                  color: AppColors.textMuted.withValues(
                                    alpha: 0.75,
                                  ),
                                ),
                                children: [
                                  const TextSpan(text: '2026 • Powered by '),
                                  TextSpan(
                                    text: 'Semangkamedia',
                                    style: TextStyle(
                                      color: AppColors.primaryTealDark
                                          .withValues(alpha: 0.85),
                                      fontWeight: FontWeight.w600,
                                      decorationColor: AppColors.primaryTealDark
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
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
    );
  }
}
