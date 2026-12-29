import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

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

