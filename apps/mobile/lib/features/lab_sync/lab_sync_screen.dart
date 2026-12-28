import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models/toefl_models.dart';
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

  @override
  void initState() {
    super.initState();
    _generateCode();
  }

  Future<void> _generateCode() async {
    setState(() => _isGenerating = true);
    final session = await ref
        .read(apiClientProvider)
        .createLabHandoff(drillId: 'adaptive_warmup');
    if (!mounted) return;
    setState(() {
      _session = session;
      _isGenerating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final drillsAsync = ref.watch(drillsProvider('all'));
    final cachedIds = ref.watch(cachedDrillIdsProvider);
    final textTheme = Theme.of(context).textTheme;
    final handoffCode = _session?.code ?? 'TFL842';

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
          Text('Semi-Offline Mode', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Download Reading & Listening packs for campus areas without Wi-Fi.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          drillsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('Unable to load offline packs'),
            data: (drills) {
              final offlineEligible = drills
                  .where((d) => d.isOfflineReady)
                  .toList();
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
