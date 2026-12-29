import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/toefl_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/shared_widgets.dart';

/// Route `/admin/reports`.
class AdminReportsPage extends ConsumerStatefulWidget {
  const AdminReportsPage({super.key});

  @override
  ConsumerState<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends ConsumerState<AdminReportsPage> {
  bool _exporting = false;
  String? _csvPreview;
  List<_StudentReportRow> _reportRows = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted || _csvPreview != null || _exporting) return;
      final cohortId =
          ref.read(cohortAnalyticsProvider).value?.cohortId ??
          '6650a1b2c3d4e5f600000010';
      _exportCsv(cohortId, copyToClipboard: false);
    });
  }

  Future<void> _exportCsv(String cohortId, {bool copyToClipboard = true}) async {
    setState(() => _exporting = true);
    try {
      final csv = await ref.read(apiClientProvider).exportCohortCsv(cohortId);
      final parsedRows = _parseCohortCsv(csv);
      if (!mounted) return;
      setState(() {
        _csvPreview = csv;
        _reportRows = parsedRows;
        _exporting = false;
      });
      if (copyToClipboard) {
        await Clipboard.setData(ClipboardData(text: csv));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('toefl-cohort-report.csv copied to clipboard'),
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.errorCoral),
      );
    }
  }

  List<_StudentReportRow> _parseCohortCsv(String csv) {
    final lines = csv
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.length <= 1) return const [];
    final rows = <_StudentReportRow>[];
    for (var i = 1; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (cols.length < 9) continue;
      rows.add(
        _StudentReportRow(
          studentId: cols[0],
          name: cols[1],
          email: cols[2],
          cohortName: cols[3],
          currentBand: double.tryParse(cols[4]) ?? 0.0,
          targetBand: double.tryParse(cols[5]) ?? 0.0,
          attemptCount: int.tryParse(cols[6]) ?? 0,
          aiCreditsUsed: int.tryParse(cols[7]) ?? 0,
          aiCreditsLimit: int.tryParse(cols[8]) ?? 25,
        ),
      );
    }
    return rows;
  }

  List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(current.toString());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    result.add(current.toString());
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final analyticsAsync = ref.watch(cohortAnalyticsProvider);
    final analytics = analyticsAsync.value;
    final cohortId = analytics?.cohortId ?? '6650a1b2c3d4e5f600000010';
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        CompactHeader(
          title: 'Reports & Final Scores',
          subtitle: analytics?.cohortName ?? 'Cohort Evaluation',
          trailing: PrimaryCtaButton(
            label: 'Export CSV',
            isFullWidth: false,
            isLoading: _exporting,
            leadingIcon: Icons.download_rounded,
            onPressed: () => _exportCsv(cohortId),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (analytics != null)
          LayoutBuilder(
            builder: (context, constraints) {
              final isTwoCol = constraints.maxWidth >= 760;
              final cardWidth = isTwoCol
                  ? (constraints.maxWidth - AppSpacing.md) / 2
                  : constraints.maxWidth;

              final trendCard = Container(
                width: cardWidth,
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('7-Day Band Trend', style: textTheme.titleMedium),
                        BandBadge(
                          label: 'Avg ${analytics.averageBand.toStringAsFixed(1)}',
                          tone: BandBadgeTone.teal,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: analytics.bandTrend.isEmpty
                          ? Center(
                              child: Text(
                                'No trend data available yet.',
                                style: textTheme.bodySmall,
                              ),
                            )
                          : CustomPaint(
                              painter: _ReportTrendPainter(
                                points: analytics.bandTrend,
                              ),
                            ),
                    ),
                  ],
                ),
              );

              final skillCard = Container(
                width: cardWidth,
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
                    Text('Skill Score Breakdown', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.md),
                    SkillProgressBar(
                      label: 'Reading',
                      bandScore: analytics.readingBand,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Listening',
                      bandScore: analytics.listeningBand,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Speaking',
                      bandScore: analytics.speakingBand,
                      fillColor: AppColors.accentLime,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SkillProgressBar(
                      label: 'Writing',
                      bandScore: analytics.writingBand,
                    ),
                  ],
                ),
              );

              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [trendCard, skillCard],
              );
            },
          ),
        const SizedBox(height: AppSpacing.xl),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Final Student Scores', style: textTheme.titleMedium),
                  if (_csvPreview != null)
                    TextButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(
                          ClipboardData(text: _csvPreview!),
                        );
                        if (!mounted) return;
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('CSV copied to clipboard'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: AppSizes.iconSm),
                      label: const Text('Copy CSV'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_exporting && _reportRows.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_reportRows.isEmpty)
                const FeedbackBanner(
                  title: 'No student rows loaded',
                  reason: 'Click Export CSV to load and copy cohort scores.',
                  tone: FeedbackTone.info,
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Student')),
                      DataColumn(label: Text('Current Band'), numeric: true),
                      DataColumn(label: Text('Target Band'), numeric: true),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Attempts'), numeric: true),
                      DataColumn(label: Text('AI Credits')),
                    ],
                    rows: _reportRows.map((row) {
                      final achieved = row.currentBand >= row.targetBand;
                      return DataRow(
                        cells: [
                          DataCell(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  row.name,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  row.email,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Text(
                              row.currentBand.toStringAsFixed(1),
                              style: textTheme.titleSmall,
                            ),
                          ),
                          DataCell(Text(row.targetBand.toStringAsFixed(1))),
                          DataCell(
                            BandBadge(
                              label: achieved ? 'Target Met' : 'In Progress',
                              tone: achieved
                                  ? BandBadgeTone.success
                                  : BandBadgeTone.lime,
                            ),
                          ),
                          DataCell(Text('${row.attemptCount}')),
                          DataCell(
                            Text('${row.aiCreditsUsed}/${row.aiCreditsLimit}'),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudentReportRow {
  const _StudentReportRow({
    required this.studentId,
    required this.name,
    required this.email,
    required this.cohortName,
    required this.currentBand,
    required this.targetBand,
    required this.attemptCount,
    required this.aiCreditsUsed,
    required this.aiCreditsLimit,
  });

  final String studentId;
  final String name;
  final String email;
  final String cohortName;
  final double currentBand;
  final double targetBand;
  final int attemptCount;
  final int aiCreditsUsed;
  final int aiCreditsLimit;
}

class _ReportTrendPainter extends CustomPainter {
  _ReportTrendPainter({required this.points});

  final List<BandTrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const double maxBand = 6.0;
    const double minBand = 1.0;

    final gridPaint = Paint()
      ..color = AppColors.borderSubtle
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final linePaint = Paint()
      ..color = AppColors.primaryTeal
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()..color = AppColors.accentLime;
    final path = Path();
    final stepX =
        points.length > 1 ? size.width / (points.length - 1) : size.width;

    for (var i = 0; i < points.length; i++) {
      final x = points.length > 1 ? stepX * i : size.width / 2;
      final normalized =
          ((points[i].averageBand - minBand) / (maxBand - minBand))
              .clamp(0.0, 1.0);
      final y = size.height - (normalized * (size.height - 16)) - 8;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4.5, dotPaint);
    }

    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _ReportTrendPainter oldDelegate) =>
      oldDelegate.points != points;
}

