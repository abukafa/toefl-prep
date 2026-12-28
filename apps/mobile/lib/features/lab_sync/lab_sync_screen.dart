import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models/toefl_models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/shared_widgets.dart';

class LabSyncScreen extends ConsumerStatefulWidget {
  const LabSyncScreen({super.key});

  @override
  ConsumerState<LabSyncScreen> createState() => _LabSyncScreenState();
}

class _LabSyncScreenState extends ConsumerState<LabSyncScreen> {
  LabHandoffSession? _session;
  bool _isGenerating = false;
  final _claimController = TextEditingController();
  bool _isClaiming = false;
  String? _claimError;
  String? _generateError;

  @override
  void dispose() {
    _claimController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _generateCode();
  }

  Future<void> _generateCode() async {
    setState(() {
      _isGenerating = true;
      _generateError = null;
    });
    try {
      final drills = ref.read(drillsProvider('all')).value ?? const [];
      final targetDrillId = drills.isNotEmpty
          ? drills.first.id
          : '6650a1b2c3d4e5f600000101';
      final session = await ref
          .read(apiClientProvider)
          .createLabHandoff(drillId: targetDrillId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _isGenerating = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _generateError = e.message;
        _isGenerating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _generateError = 'Unable to generate handoff code.';
        _isGenerating = false;
      });
    }
  }

  Future<void> _claimCode() async {
    final code = _claimController.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _isClaiming = true;
      _claimError = null;
    });
    try {
      final session = await ref.read(apiClientProvider).claimLabHandoff(code);
      if (!mounted) return;
      setState(() => _isClaiming = false);
      context.push('/drills/${session.drillId}');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _claimError = e.message;
        _isClaiming = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final drillsAsync = ref.watch(drillsProvider('all'));
    final cachedIds = ref.watch(cachedDrillIdsProvider);
    final textTheme = Theme.of(context).textTheme;
    final handoffCode =
        (_session?.code.isNotEmpty == true) ? _session!.code : '------';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const CompactHeader(
            title: 'Lab Sync',
            subtitle: 'Desktop lab handoff & offline cache',
            trailing: BandBadge(
              label: 'Desktop Ready',
              tone: BandBadgeTone.teal,
              icon: Icons.computer_rounded,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: AppShadows.subtleCard,
            ),
            child: Column(
              children: [
                Text('Desktop Lab Handoff', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Scan QR or enter code on UPT Bahasa PC',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBg,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: QrImageView(
                    data: 'toefl://handoff/$handoffCode',
                    version: QrVersions.auto,
                    size: 148,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: AppColors.primaryTealDark,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  handoffCode,
                  style: textTheme.headlineMedium?.copyWith(
                    letterSpacing: 6,
                    color: AppColors.primaryTealDark,
                  ),
                ),
                if (_generateError != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  FeedbackBanner(
                    title: 'Sync unavailable',
                    reason: _generateError!,
                    tone: FeedbackTone.error,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                PrimaryCtaButton(
                  label: 'Generate New Code',
                  leadingIcon: Icons.refresh_rounded,
                  isLoading: _isGenerating,
                  onPressed: _generateCode,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Join Session on This Device', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Enter a 6-digit handoff code from your phone to continue on desktop/lab.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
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
                TextField(
                  controller: _claimController,
                  decoration: InputDecoration(
                    labelText: '6-Digit Handoff Code',
                    hintText: 'e.g. 482910',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
                if (_claimError != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  FeedbackBanner(
                    title: 'Cannot claim code',
                    reason: _claimError!,
                    tone: FeedbackTone.error,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                PrimaryCtaButton(
                  label: 'Claim & Start Session',
                  variant: PrimaryCtaVariant.lime,
                  isLoading: _isClaiming,
                  leadingIcon: Icons.play_arrow_rounded,
                  onPressed: _isClaiming ? null : _claimCode,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Semi-Offline Mode', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Download Reading & Listening packs for campus areas without Wi-Fi.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          drillsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => FeedbackBanner(
              title: 'Unable to load offline packs',
              reason: 'Check your connection and try again.',
              tone: FeedbackTone.error,
            ),
            data: (drills) {
              final offlineEligible = drills
                  .where((d) => d.isOfflineReady)
                  .toList();
              if (offlineEligible.isEmpty) {
                return const FeedbackBanner(
                  title: 'No offline packs available',
                  reason: 'Published offline-ready drills will appear here.',
                  tone: FeedbackTone.info,
                );
              }
              return Column(
                children: [
                  for (final pack in offlineEligible) ...[
                    MetricCard(
                      title: pack.title,
                      meta: pack.metaLabel,
                      trailing: Switch.adaptive(
                        value: cachedIds.contains(pack.id),
                        activeColor: AppColors.primaryTeal,
                        onChanged: (_) => ref
                            .read(cachedDrillIdsProvider.notifier)
                            .toggleOfflinePack(pack),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
