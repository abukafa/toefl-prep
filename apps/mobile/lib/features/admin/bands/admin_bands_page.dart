import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

/// Master Data: Skala Band (1.0–6.0) & Scoring Weights
class AdminBandsPage extends ConsumerStatefulWidget {
  const AdminBandsPage({super.key});

  @override
  ConsumerState<AdminBandsPage> createState() =>
      _AdminBandsPageState();
}

class _AdminBandsPageState extends ConsumerState<AdminBandsPage> {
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
