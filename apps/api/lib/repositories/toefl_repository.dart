import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:mongo_dart/mongo_dart.dart';

import '../db/mongo_schema.dart';
import '../utils/token_service.dart';

/// Paginated list result returned by repository queries.
class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<T> items;
  final int page;
  final int limit;
  final int total;

  int get totalPages => total == 0 ? 1 : ((total + limit - 1) ~/ limit);

  Map<String, dynamic> toMeta() => <String, dynamic>{
        'page': page,
        'limit': limit,
        'total': total,
        'totalPages': totalPages,
      };
}

/// Outcome of an atomic AI credit check-and-deduct operation.
class AiCreditConsumeResult {
  const AiCreditConsumeResult._({
    required this.allowed,
    required this.userNotFound,
    required this.used,
    required this.limit,
    required this.resetAt,
  });

  factory AiCreditConsumeResult.allowed({
    required int used,
    required int limit,
    required String resetAt,
  }) =>
      AiCreditConsumeResult._(
        allowed: true,
        userNotFound: false,
        used: used,
        limit: limit,
        resetAt: resetAt,
      );

  factory AiCreditConsumeResult.exceeded({
    required int used,
    required int limit,
    required String resetAt,
  }) =>
      AiCreditConsumeResult._(
        allowed: false,
        userNotFound: false,
        used: used,
        limit: limit,
        resetAt: resetAt,
      );

  factory AiCreditConsumeResult.notFound() => const AiCreditConsumeResult._(
        allowed: false,
        userNotFound: true,
        used: 0,
        limit: 0,
        resetAt: '',
      );

  final bool allowed;
  final bool userNotFound;
  final int used;
  final int limit;
  final String resetAt;

  int get remaining => max(0, limit - used);
}

/// Abstract data access interface for TOEFL API.
abstract class ToeflRepository {
  Future<void> init();
  Future<void> close();

  Future<Map<String, dynamic>?> findUserByEmail(String email);
  Future<Map<String, dynamic>?> findUserById(String id);
  Future<Map<String, dynamic>?> updateUserPrivacyConsent({
    required String userId,
    bool? voiceRetention,
    bool? campusAnalytics,
  });
  Future<Map<String, dynamic>?> getCohortById(String id);

  Future<PaginatedResult<Map<String, dynamic>>> listDrills({
    String? section,
    String? type,
    bool? offlineOnly,
    int page = 1,
    int limit = 20,
  });

  Future<Map<String, dynamic>?> getDrillWithQuestions(String id);
  Future<Map<String, dynamic>?> findQuestionById(String id);

  Future<Map<String, dynamic>> createAttempt({
    required String userId,
    String? cohortId,
    String? drillId,
    required String questionId,
    Object? userResponse,
    bool? isCorrect,
    String? audioStorageKey,
    String? transcript,
    Map<String, dynamic>? aiEvaluation,
    required int durationSec,
  });

  Future<Map<String, dynamic>> getUserStudySummary(String userId);

  /// Atomically checks `used < limit` and increments `aiCredits.used` by 1.
  Future<AiCreditConsumeResult> consumeAiCredit(String userId);

  Future<Map<String, dynamic>> createLabHandoff({
    required String userId,
    String? drillId,
    required String mode,
  });

  Future<Map<String, dynamic>?> claimLabHandoff(String code);

  Future<Map<String, dynamic>?> getCohortAnalytics({
    String? cohortId,
    int days = 7,
    required String requestUserId,
    required String requestUserRole,
  });

  Future<PaginatedResult<Map<String, dynamic>>> listQuestions({
    String? section,
    String? subSkill,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  });

  Future<Map<String, dynamic>> createQuestion(Map<String, dynamic> data);
  Future<Map<String, dynamic>?> updateQuestion(
    String id,
    Map<String, dynamic> patch,
  );
  Future<Map<String, dynamic>?> archiveQuestion(String id);

  Future<List<Map<String, dynamic>>> getCohortExportRows({
    required String cohortId,
    DateTime? from,
    DateTime? to,
  });
}

/// Selects [MongoToeflRepository] when `MONGODB_URI` is set, otherwise
/// falls back to [InMemoryToeflRepository].
ToeflRepository createToeflRepository({String? mongoUri, String? seedPath}) {
  final uri = mongoUri ?? Platform.environment['MONGODB_URI'] ?? '';
  if (uri.trim().isNotEmpty) {
    return MongoToeflRepository(uri.trim());
  }
  return InMemoryToeflRepository(seedPath: seedPath);
}

/// In-memory repository backed by `scripts/seed_mvp.json` (with embedded fallback).
class InMemoryToeflRepository implements ToeflRepository {
  InMemoryToeflRepository({this.seedPath});

  final String? seedPath;

  final List<Map<String, dynamic>> _users = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _cohorts = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _mediaAssets = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _questions = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _drills = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _attempts = <Map<String, dynamic>>[];
  final Map<String, Map<String, dynamic>> _labHandoffs =
      <String, Map<String, dynamic>>{};

  final Random _rng = Random.secure();
  bool _initialized = false;

  @override
  Future<void> init() async {
    if (_initialized) return;
    final seed = _loadSeedJson();
    _users
      ..clear()
      ..addAll(_cloneList(seed['users']));
    _cohorts
      ..clear()
      ..addAll(_cloneList(seed['cohorts']));
    _mediaAssets
      ..clear()
      ..addAll(_cloneList(seed['media_assets']));
    _questions
      ..clear()
      ..addAll(_cloneList(seed['questions']));
    _drills
      ..clear()
      ..addAll(_cloneList(seed['drills']));
    _attempts
      ..clear()
      ..addAll(_cloneList(seed['attempts']));
    _initialized = true;
  }

  @override
  Future<void> close() async {}

  Map<String, dynamic> _loadSeedJson() {
    final candidates = <String>[
      if (seedPath != null) seedPath!,
      '../../scripts/seed_mvp.json',
      '../scripts/seed_mvp.json',
      'scripts/seed_mvp.json',
    ];
    for (final path in candidates) {
      final file = File(path);
      if (file.existsSync()) {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    }
    return _embeddedFallbackSeed();
  }

  List<Map<String, dynamic>> _cloneList(Object? raw) {
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>)
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> findUserByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    for (final u in _users) {
      if ((u['email'] as String?)?.toLowerCase() == normalized) {
        return _cloneMap(u);
      }
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> findUserById(String id) async {
    for (final u in _users) {
      if (u['_id'] == id) return _cloneMap(u);
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> updateUserPrivacyConsent({
    required String userId,
    bool? voiceRetention,
    bool? campusAnalytics,
  }) async {
    for (final u in _users) {
      if (u['_id'] == userId) {
        final current =
            (u['privacyConsent'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        final updated = <String, dynamic>{
          'voiceRetention':
              voiceRetention ?? (current['voiceRetention'] as bool? ?? true),
          'campusAnalytics':
              campusAnalytics ?? (current['campusAnalytics'] as bool? ?? true),
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        };
        u['privacyConsent'] = updated;
        return _cloneMap(updated);
      }
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> getCohortById(String id) async {
    for (final c in _cohorts) {
      if (c['_id'] == id) return _cloneMap(c);
    }
    return null;
  }

  @override
  Future<PaginatedResult<Map<String, dynamic>>> listDrills({
    String? section,
    String? type,
    bool? offlineOnly,
    int page = 1,
    int limit = 20,
  }) async {
    final filtered = _drills.where((d) {
      if (d['status'] == ContentStatus.archived) return false;
      if (section != null && section.isNotEmpty && d['section'] != section) {
        return false;
      }
      if (type != null && type.isNotEmpty && d['type'] != type) {
        return false;
      }
      if (offlineOnly == true && d['isOfflineReady'] != true) {
        return false;
      }
      return true;
    }).toList();

    final total = filtered.length;
    final start = (page - 1) * limit;
    final pageItems = start >= total
        ? <Map<String, dynamic>>[]
        : filtered.skip(start).take(limit).map((d) {
            final qIds = (d['questionIds'] as List?) ?? const <Object>[];
            return <String, dynamic>{
              'id': d['_id'],
              'title': d['title'],
              'type': d['type'],
              'section': d['section'],
              'estimatedMinutes': d['estimatedMinutes'],
              'questionCount': qIds.length,
              'isOfflineReady': d['isOfflineReady'] == true,
              'status': d['status'],
            };
          }).toList();

    return PaginatedResult<Map<String, dynamic>>(
      items: pageItems,
      page: page,
      limit: limit,
      total: total,
    );
  }

  @override
  Future<Map<String, dynamic>?> getDrillWithQuestions(String id) async {
    Map<String, dynamic>? drill;
    for (final d in _drills) {
      if (d['_id'] == id && d['status'] != ContentStatus.archived) {
        drill = d;
        break;
      }
    }
    if (drill == null) return null;

    final qIds =
        ((drill['questionIds'] as List?) ?? const <Object>[]).cast<String>();
    final questionsById = <String, Map<String, dynamic>>{
      for (final q in _questions)
        if (q['_id'] is String && q['status'] != ContentStatus.archived)
          q['_id'] as String: q,
    };
    final mediaById = <String, Map<String, dynamic>>{
      for (final m in _mediaAssets)
        if (m['_id'] is String) m['_id'] as String: m,
    };

    final resolvedQuestions = <Map<String, dynamic>>[];
    for (final qId in qIds) {
      final q = questionsById[qId];
      if (q == null) continue;
      final mediaId = q['mediaAssetId'] as String?;
      final media = mediaId != null ? mediaById[mediaId] : null;
      resolvedQuestions.add(<String, dynamic>{
        'id': q['_id'],
        'section': q['section'],
        'subSkill': q['subSkill'],
        'difficultyBand': q['difficultyBand'],
        'prompt': q['prompt'],
        'passage': q['passage'],
        'media': media == null
            ? null
            : <String, dynamic>{
                'id': media['_id'],
                'type': media['type'],
                'cdnUrl': media['cdnUrl'],
                'durationSec': media['durationSec'],
                'mimeType': media['mimeType'],
              },
        'options': q['options'] ?? const <Object>[],
        'rubricHint': q['rubricHint'],
      });
    }

    return <String, dynamic>{
      'id': drill['_id'],
      'title': drill['title'],
      'type': drill['type'],
      'section': drill['section'],
      'estimatedMinutes': drill['estimatedMinutes'],
      'isOfflineReady': drill['isOfflineReady'] == true,
      'questions': resolvedQuestions,
    };
  }

  @override
  Future<Map<String, dynamic>?> findQuestionById(String id) async {
    for (final q in _questions) {
      if (q['_id'] == id) return _cloneMap(q);
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>> createAttempt({
    required String userId,
    String? cohortId,
    String? drillId,
    required String questionId,
    Object? userResponse,
    bool? isCorrect,
    String? audioStorageKey,
    String? transcript,
    Map<String, dynamic>? aiEvaluation,
    required int durationSec,
  }) async {
    final attemptId = ObjectId().oid;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final doc = <String, dynamic>{
      '_id': attemptId,
      'userId': userId,
      'cohortId': cohortId,
      'drillId': drillId,
      'questionId': questionId,
      'userResponse': userResponse,
      'isCorrect': isCorrect,
      'audioStorageKey': audioStorageKey,
      'transcript': transcript,
      'aiEvaluation': aiEvaluation,
      'lecturerOverride': null,
      'durationSec': durationSec,
      'createdAt': nowIso,
    };
    _attempts.add(doc);

    // Update user's currentBand gently on graded attempts.
    double updatedBand = 4.0;
    for (final u in _users) {
      if (u['_id'] == userId) {
        final current = (u['currentBand'] as num?)?.toDouble() ?? 4.0;
        if (isCorrect == true) {
          updatedBand = min(6.0, ((current + 0.1) * 10).round() / 10.0);
        } else if (aiEvaluation != null && aiEvaluation['bandScore'] is num) {
          final aiBand = (aiEvaluation['bandScore'] as num).toDouble();
          updatedBand = (((current * 0.7) + (aiBand * 0.3)) * 10).round() / 10.0;
        } else {
          updatedBand = current;
        }
        u['currentBand'] = updatedBand;
        break;
      }
    }

    return <String, dynamic>{
      'attemptId': attemptId,
      'updatedCurrentBand': updatedBand,
      'createdAt': nowIso,
    };
  }

  @override
  Future<Map<String, dynamic>> getUserStudySummary(String userId) async {
    final userAttempts = _attempts.where((a) => a['userId'] == userId).toList();
    final totalSec = userAttempts.fold<int>(
      0,
      (sum, a) => sum + ((a['durationSec'] as num?)?.toInt() ?? 0),
    );
    final today = DateTime.now().toUtc();
    final todaySec = userAttempts.where((a) {
      final created = DateTime.tryParse(a['createdAt'] as String? ?? '');
      return created != null &&
          created.year == today.year &&
          created.month == today.month &&
          created.day == today.day;
    }).fold<int>(
      0,
      (sum, a) => sum + ((a['durationSec'] as num?)?.toInt() ?? 0),
    );

    return <String, dynamic>{
      'todayMinutes': (todaySec / 60).ceil(),
      'totalHours': ((totalSec / 3600) * 10).round() / 10.0,
      'streakDays': userAttempts.isEmpty ? 1 : min(30, userAttempts.length + 1),
    };
  }

  @override
  Future<AiCreditConsumeResult> consumeAiCredit(String userId) async {
    // Synchronous check-and-increment ensures atomicity within the Dart isolate.
    for (final u in _users) {
      if (u['_id'] == userId) {
        final credits = u['aiCredits'] as Map<String, dynamic>?;
        final used = (credits?['used'] as num?)?.toInt() ?? 0;
        final limit = (credits?['limit'] as num?)?.toInt() ?? 0;
        final resetAt =
            credits?['resetAt'] as String? ?? '2027-01-01T00:00:00Z';

        if (used >= limit) {
          return AiCreditConsumeResult.exceeded(
            used: used,
            limit: limit,
            resetAt: resetAt,
          );
        }

        final nextUsed = used + 1;
        if (credits != null) {
          credits['used'] = nextUsed;
        } else {
          u['aiCredits'] = <String, dynamic>{
            'used': nextUsed,
            'limit': limit,
            'resetAt': resetAt,
          };
        }
        return AiCreditConsumeResult.allowed(
          used: nextUsed,
          limit: limit,
          resetAt: resetAt,
        );
      }
    }
    return AiCreditConsumeResult.notFound();
  }

  @override
  Future<Map<String, dynamic>> createLabHandoff({
    required String userId,
    String? drillId,
    required String mode,
  }) async {
    final code = (100000 + _rng.nextInt(900000)).toString();
    final expiresAt =
        DateTime.now().toUtc().add(const Duration(minutes: 10)).toIso8601String();
    final record = <String, dynamic>{
      'code': code,
      'status': 'active',
      'userId': userId,
      'drillId': drillId,
      'mode': mode,
      'expiresAt': expiresAt,
    };
    _labHandoffs[code] = record;
    return <String, dynamic>{
      'code': code,
      'status': 'active',
      'drillId': drillId,
      'mode': mode,
      'expiresAt': expiresAt,
    };
  }

  @override
  Future<Map<String, dynamic>?> claimLabHandoff(String code) async {
    final record = _labHandoffs[code];
    if (record == null) return null;
    final expiresAt = DateTime.tryParse(record['expiresAt'] as String? ?? '');
    if (expiresAt == null || DateTime.now().toUtc().isAfter(expiresAt)) {
      _labHandoffs.remove(code);
      return null;
    }
    return <String, dynamic>{
      'code': record['code'],
      'status': 'active',
      'drillId': record['drillId'],
      'mode': record['mode'],
      'expiresAt': record['expiresAt'],
    };
  }

  @override
  Future<Map<String, dynamic>?> getCohortAnalytics({
    String? cohortId,
    int days = 7,
    required String requestUserId,
    required String requestUserRole,
  }) async {
    String? targetCohortId = cohortId;
    if (targetCohortId == null || targetCohortId.isEmpty) {
      final user = await findUserById(requestUserId);
      targetCohortId = user?['cohortId'] as String?;
    }
    if (targetCohortId == null && _cohorts.isNotEmpty) {
      targetCohortId = _cohorts.first['_id'] as String?;
    }
    if (targetCohortId == null) return null;

    final cohort = await getCohortById(targetCohortId);
    if (cohort == null) return null;

    final students = _users
        .where((u) => u['role'] == UserRoles.student && u['cohortId'] == targetCohortId)
        .toList();

    final avgBand = students.isEmpty
        ? 0.0
        : ((students.fold<double>(
                      0.0,
                      (sum, u) => sum + ((u['currentBand'] as num?)?.toDouble() ?? 0.0),
                    ) /
                    students.length) *
                10)
                .round() /
            10.0;

    final achievedCount = students.where((u) {
      final current = (u['currentBand'] as num?)?.toDouble() ?? 0.0;
      final target = (u['targetBand'] as num?)?.toDouble() ?? 6.0;
      return current >= target;
    }).length;

    final targetPercent = students.isEmpty
        ? 0.0
        : (((achievedCount / students.length) * 100) * 10).round() / 10.0;

    final pendingReviews = _attempts.where((a) {
      return a['cohortId'] == targetCohortId &&
          a['aiEvaluation'] != null &&
          a['lecturerOverride'] == null;
    }).length;

    final now = DateTime.now().toUtc();
    final trend = List<Map<String, dynamic>>.generate(min(days, 7), (i) {
      final day = now.subtract(Duration(days: min(days, 7) - 1 - i));
      final dateStr = day.toIso8601String().substring(0, 10);
      final delta = (min(days, 7) - 1 - i) * 0.05;
      final band = max(1.0, ((avgBand - delta) * 10).round() / 10.0);
      return <String, dynamic>{'date': dateStr, 'averageBand': band};
    });

    return <String, dynamic>{
      'cohortId': cohort['_id'],
      'cohortName': cohort['name'],
      'summary': <String, dynamic>{
        'activeStudents': students.length,
        'averageBand': avgBand,
        'targetAchievedPercent': targetPercent,
        'pendingAiReviews': pendingReviews,
      },
      'skillBreakdown': <String, dynamic>{
        'reading': min(6.0, ((avgBand + 0.2) * 10).round() / 10.0),
        'listening': avgBand,
        'speaking': max(1.0, ((avgBand - 0.2) * 10).round() / 10.0),
        'writing': avgBand,
      },
      'bandTrend': trend,
    };
  }

  @override
  Future<PaginatedResult<Map<String, dynamic>>> listQuestions({
    String? section,
    String? subSkill,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final searchLower = search?.trim().toLowerCase();
    final filtered = _questions.where((q) {
      if (section != null && section.isNotEmpty && q['section'] != section) {
        return false;
      }
      if (subSkill != null && subSkill.isNotEmpty && q['subSkill'] != subSkill) {
        return false;
      }
      if (status != null && status.isNotEmpty && q['status'] != status) {
        return false;
      }
      if (searchLower != null && searchLower.isNotEmpty) {
        final prompt = (q['prompt'] as String? ?? '').toLowerCase();
        final passage = (q['passage'] as String? ?? '').toLowerCase();
        if (!prompt.contains(searchLower) && !passage.contains(searchLower)) {
          return false;
        }
      }
      return true;
    }).toList();

    final total = filtered.length;
    final start = (page - 1) * limit;
    final items = start >= total
        ? <Map<String, dynamic>>[]
        : filtered.skip(start).take(limit).map(_formatAdminQuestion).toList();

    return PaginatedResult<Map<String, dynamic>>(
      items: items,
      page: page,
      limit: limit,
      total: total,
    );
  }

  @override
  Future<Map<String, dynamic>> createQuestion(Map<String, dynamic> data) async {
    final id = ObjectId().oid;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final doc = <String, dynamic>{
      '_id': id,
      'section': data['section'],
      'subSkill': data['subSkill'],
      'difficultyBand': (data['difficultyBand'] as num).toDouble(),
      'prompt': data['prompt'],
      'passage': data['passage'],
      'mediaAssetId': data['mediaAssetId'],
      'options': data['options'] ?? <Object>[],
      'correctAnswer': data['correctAnswer'],
      'explanation': data['explanation'] ?? '',
      'rubricHint': data['rubricHint'],
      'status': data['status'] ?? ContentStatus.published,
      'version': 1,
      'updatedAt': nowIso,
    };
    _questions.add(doc);
    return _formatAdminQuestion(doc);
  }

  @override
  Future<Map<String, dynamic>?> updateQuestion(
    String id,
    Map<String, dynamic> patch,
  ) async {
    for (final q in _questions) {
      if (q['_id'] == id) {
        const editableFields = <String>{
          'section',
          'subSkill',
          'difficultyBand',
          'prompt',
          'passage',
          'mediaAssetId',
          'options',
          'correctAnswer',
          'explanation',
          'rubricHint',
          'status',
        };
        for (final entry in patch.entries) {
          if (editableFields.contains(entry.key)) {
            q[entry.key] = entry.key == 'difficultyBand' && entry.value is num
                ? (entry.value as num).toDouble()
                : entry.value;
          }
        }
        q['version'] = ((q['version'] as num?)?.toInt() ?? 1) + 1;
        q['updatedAt'] = DateTime.now().toUtc().toIso8601String();
        return _formatAdminQuestion(q);
      }
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> archiveQuestion(String id) async {
    for (final q in _questions) {
      if (q['_id'] == id) {
        final nowIso = DateTime.now().toUtc().toIso8601String();
        q['status'] = ContentStatus.archived;
        q['updatedAt'] = nowIso;
        return <String, dynamic>{
          'id': q['_id'],
          'status': ContentStatus.archived,
          'updatedAt': nowIso,
        };
      }
    }
    return null;
  }

  @override
  Future<List<Map<String, dynamic>>> getCohortExportRows({
    required String cohortId,
    DateTime? from,
    DateTime? to,
  }) async {
    final cohort = await getCohortById(cohortId);
    if (cohort == null) return <Map<String, dynamic>>[];

    final students = _users
        .where((u) => u['role'] == UserRoles.student && u['cohortId'] == cohortId)
        .toList();

    return students.map((u) {
      final userId = u['_id'] as String;
      final userAttempts = _attempts.where((a) {
        if (a['userId'] != userId) return false;
        final created = DateTime.tryParse(a['createdAt'] as String? ?? '');
        if (from != null && created != null && created.isBefore(from)) {
          return false;
        }
        if (to != null && created != null && created.isAfter(to)) {
          return false;
        }
        return true;
      }).toList();
      final credits = u['aiCredits'] as Map<String, dynamic>? ?? const <String, dynamic>{};
      return <String, dynamic>{
        'studentId': userId,
        'name': u['name'],
        'email': u['email'],
        'cohortName': cohort['name'],
        'currentBand': u['currentBand'],
        'targetBand': u['targetBand'],
        'attemptCount': userAttempts.length,
        'aiCreditsUsed': credits['used'] ?? 0,
        'aiCreditsLimit': credits['limit'] ?? 25,
      };
    }).toList();
  }

  Map<String, dynamic> _formatAdminQuestion(Map<String, dynamic> q) =>
      <String, dynamic>{
        'id': q['_id'],
        'section': q['section'],
        'subSkill': q['subSkill'],
        'difficultyBand': q['difficultyBand'],
        'prompt': q['prompt'],
        'passage': q['passage'],
        'mediaAssetId': q['mediaAssetId'],
        'options': q['options'] ?? const <Object>[],
        'correctAnswer': q['correctAnswer'],
        'explanation': q['explanation'],
        'rubricHint': q['rubricHint'],
        'status': q['status'],
        'version': q['version'] ?? 1,
        'updatedAt': q['updatedAt'],
      };

  Map<String, dynamic> _cloneMap(Map<String, dynamic> m) =>
      jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  Map<String, dynamic> _embeddedFallbackSeed() {
    final cohortId = '6650a1b2c3d4e5f600000010';
    final q1Id = '6650a1b2c3d4e5f600000201';
    final q2Id = '6650a1b2c3d4e5f600000202';
    return <String, dynamic>{
      'cohorts': <Map<String, dynamic>>[
        <String, dynamic>{
          '_id': cohortId,
          'name': 'Class TOEFL-A (MVP Pilot)',
          'institution': 'UPT Bahasa Poltekkes Tasikmalaya',
          'semester': '2026/2027-1',
          'lecturerIds': <String>['6650a1b2c3d4e5f600000006'],
          'seatLimit': 50,
          'defaultAiCreditLimit': 25,
          'status': 'active',
          'createdAt': '2026-08-15T00:00:00Z',
        },
      ],
      'users': <Map<String, dynamic>>[
        <String, dynamic>{
          '_id': '6650a1b2c3d4e5f600000001',
          'name': 'Emma',
          'email': 'emma.student@poltekkes-tsm.ac.id',
          'passwordHash': TokenService.demoSeedPlaceholderHash,
          'role': 'student',
          'cohortId': cohortId,
          'targetBand': 5.5,
          'currentBand': 4.2,
          'aiCredits': <String, dynamic>{
            'used': 7,
            'limit': 25,
            'resetAt': '2027-01-01T00:00:00Z',
          },
          'privacyConsent': <String, dynamic>{
            'voiceRetention': true,
            'campusAnalytics': true,
          },
        },
        <String, dynamic>{
          '_id': '6650a1b2c3d4e5f600000006',
          'name': 'Dr. Hendra Wijaya',
          'email': 'hendra.lecturer@poltekkes-tsm.ac.id',
          'passwordHash': TokenService.demoSeedPlaceholderHash,
          'role': 'lecturer',
          'cohortId': cohortId,
          'targetBand': 6.0,
          'currentBand': 6.0,
          'aiCredits': <String, dynamic>{
            'used': 0,
            'limit': 100,
            'resetAt': '2027-01-01T00:00:00Z',
          },
          'privacyConsent': <String, dynamic>{
            'voiceRetention': true,
            'campusAnalytics': true,
          },
        },
        <String, dynamic>{
          '_id': '6650a1b2c3d4e5f600000007',
          'name': 'Admin UPT Bahasa',
          'email': 'admin@poltekkes-tsm.ac.id',
          'passwordHash': TokenService.demoSeedPlaceholderHash,
          'role': 'admin',
          'cohortId': null,
          'targetBand': 6.0,
          'currentBand': 6.0,
          'aiCredits': <String, dynamic>{
            'used': 0,
            'limit': 100,
            'resetAt': '2027-01-01T00:00:00Z',
          },
          'privacyConsent': <String, dynamic>{
            'voiceRetention': true,
            'campusAnalytics': true,
          },
        },
      ],
      'media_assets': <Map<String, dynamic>>[],
      'questions': <Map<String, dynamic>>[
        <String, dynamic>{
          '_id': q1Id,
          'section': 'reading',
          'subSkill': 'complete_the_words',
          'difficultyBand': 4.0,
          'prompt': 'Complete the missing word in the academic biology passage.',
          'passage': 'Photosynthesis is the biochemical pro____ by which plants convert light energy.',
          'mediaAssetId': null,
          'options': <Map<String, String>>[
            <String, String>{'id': 'a', 'label': 'process'},
            <String, String>{'id': 'b', 'label': 'progress'},
          ],
          'correctAnswer': 'a',
          'explanation': "'Process' accurately describes a biological mechanism.",
          'rubricHint': null,
          'status': 'published',
          'version': 1,
          'updatedAt': '2026-08-16T04:00:00Z',
        },
        <String, dynamic>{
          '_id': q2Id,
          'section': 'speaking',
          'subSkill': 'academic_lecture_summary',
          'difficultyBand': 4.5,
          'prompt': 'Summarize the professor explanation of urban heat islands.',
          'passage': null,
          'mediaAssetId': null,
          'options': <Object>[],
          'correctAnswer': null,
          'explanation': 'Include main cause and one mitigation example.',
          'rubricHint': 'Clarity, coherence, pronunciation.',
          'status': 'published',
          'version': 1,
          'updatedAt': '2026-08-16T04:00:00Z',
        },
      ],
      'drills': <Map<String, dynamic>>[
        <String, dynamic>{
          '_id': '6650a1b2c3d4e5f600000101',
          'title': 'Adaptive TOEFL Warmup',
          'type': 'adaptive_warmup',
          'section': 'mixed',
          'estimatedMinutes': 5,
          'questionIds': <String>[q1Id, q2Id],
          'isOfflineReady': true,
          'status': 'published',
          'updatedAt': '2026-08-16T05:00:00Z',
        },
      ],
      'attempts': <Map<String, dynamic>>[],
    };
  }
}

/// MongoDB repository implementation using `mongo_dart`.
class MongoToeflRepository implements ToeflRepository {
  MongoToeflRepository(this.mongoUri);

  final String mongoUri;
  late Db _db;
  final Map<String, Map<String, dynamic>> _labHandoffs =
      <String, Map<String, dynamic>>{};
  final Random _rng = Random.secure();

  @override
  Future<void> init() async {
    _db = await Db.create(mongoUri);
    await _db.open();
    await ensureIndexes(_db);
  }

  @override
  Future<void> close() async {
    await _db.close();
  }

  ObjectId? _tryOid(String? raw) {
    if (raw == null || raw.length != 24) return null;
    try {
      return ObjectId.fromHexString(raw);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _normalizeDoc(Map<String, dynamic> doc) {
    final out = <String, dynamic>{};
    for (final entry in doc.entries) {
      final v = entry.value;
      if (v is ObjectId) {
        out[entry.key] = v.oid;
      } else if (v is DateTime) {
        out[entry.key] = v.toUtc().toIso8601String();
      } else if (v is List) {
        out[entry.key] = v.map((e) => e is ObjectId ? e.oid : e).toList();
      } else if (v is Map<String, dynamic>) {
        out[entry.key] = _normalizeDoc(v);
      } else {
        out[entry.key] = v;
      }
    }
    return out;
  }

  @override
  Future<Map<String, dynamic>?> findUserByEmail(String email) async {
    final doc = await _db
        .collection(MongoCollections.users)
        .findOne(where.eq('email', email.trim().toLowerCase()));
    return doc == null ? null : _normalizeDoc(doc);
  }

  @override
  Future<Map<String, dynamic>?> findUserById(String id) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final doc = await _db
        .collection(MongoCollections.users)
        .findOne(where.id(oid));
    return doc == null ? null : _normalizeDoc(doc);
  }

  @override
  Future<Map<String, dynamic>?> updateUserPrivacyConsent({
    required String userId,
    bool? voiceRetention,
    bool? campusAnalytics,
  }) async {
    final oid = _tryOid(userId);
    if (oid == null) return null;
    final setMap = <String, dynamic>{
      'privacyConsent.updatedAt': DateTime.now().toUtc(),
      if (voiceRetention != null) 'privacyConsent.voiceRetention': voiceRetention,
      if (campusAnalytics != null)
        'privacyConsent.campusAnalytics': campusAnalytics,
    };
    final updated = await _db.collection(MongoCollections.users).findAndModify(
          query: <String, dynamic>{'_id': oid},
          update: <String, dynamic>{r'$set': setMap},
          returnNew: true,
        );
    if (updated == null) return null;
    final normalized = _normalizeDoc(updated);
    return normalized['privacyConsent'] as Map<String, dynamic>?;
  }

  @override
  Future<Map<String, dynamic>?> getCohortById(String id) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final doc = await _db
        .collection(MongoCollections.cohorts)
        .findOne(where.id(oid));
    return doc == null ? null : _normalizeDoc(doc);
  }

  @override
  Future<PaginatedResult<Map<String, dynamic>>> listDrills({
    String? section,
    String? type,
    bool? offlineOnly,
    int page = 1,
    int limit = 20,
  }) async {
    final selector = where.ne('status', ContentStatus.archived);
    if (section != null && section.isNotEmpty) {
      selector.eq('section', section);
    }
    if (type != null && type.isNotEmpty) {
      selector.eq('type', type);
    }
    if (offlineOnly == true) {
      selector.eq('isOfflineReady', true);
    }
    final col = _db.collection(MongoCollections.drills);
    final total = await col.count(selector);
    final docs = await col
        .find(selector.skip((page - 1) * limit).limit(limit))
        .toList();

    final items = docs.map((raw) {
      final d = _normalizeDoc(raw);
      final qIds = (d['questionIds'] as List?) ?? const <Object>[];
      return <String, dynamic>{
        'id': d['_id'],
        'title': d['title'],
        'type': d['type'],
        'section': d['section'],
        'estimatedMinutes': d['estimatedMinutes'],
        'questionCount': qIds.length,
        'isOfflineReady': d['isOfflineReady'] == true,
        'status': d['status'],
      };
    }).toList();

    return PaginatedResult<Map<String, dynamic>>(
      items: items,
      page: page,
      limit: limit,
      total: total,
    );
  }

  @override
  Future<Map<String, dynamic>?> getDrillWithQuestions(String id) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final rawDrill = await _db
        .collection(MongoCollections.drills)
        .findOne(where.id(oid).ne('status', ContentStatus.archived));
    if (rawDrill == null) return null;
    final drill = _normalizeDoc(rawDrill);

    final qOids = ((rawDrill['questionIds'] as List?) ?? const <Object>[])
        .whereType<ObjectId>()
        .toList();
    final qDocs = qOids.isEmpty
        ? <Map<String, dynamic>>[]
        : await _db
            .collection(MongoCollections.questions)
            .find(
              where.oneFrom('_id', qOids).ne('status', ContentStatus.archived),
            )
            .toList();

    final qById = <String, Map<String, dynamic>>{
      for (final raw in qDocs)
        (_normalizeDoc(raw)['_id'] as String): _normalizeDoc(raw),
    };

    final resolved = <Map<String, dynamic>>[];
    for (final qOid in qOids) {
      final q = qById[qOid.oid];
      if (q == null) continue;
      resolved.add(<String, dynamic>{
        'id': q['_id'],
        'section': q['section'],
        'subSkill': q['subSkill'],
        'difficultyBand': q['difficultyBand'],
        'prompt': q['prompt'],
        'passage': q['passage'],
        'media': null,
        'options': q['options'] ?? const <Object>[],
        'rubricHint': q['rubricHint'],
      });
    }

    return <String, dynamic>{
      'id': drill['_id'],
      'title': drill['title'],
      'type': drill['type'],
      'section': drill['section'],
      'estimatedMinutes': drill['estimatedMinutes'],
      'isOfflineReady': drill['isOfflineReady'] == true,
      'questions': resolved,
    };
  }

  @override
  Future<Map<String, dynamic>?> findQuestionById(String id) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final doc = await _db
        .collection(MongoCollections.questions)
        .findOne(where.id(oid));
    return doc == null ? null : _normalizeDoc(doc);
  }

  @override
  Future<Map<String, dynamic>> createAttempt({
    required String userId,
    String? cohortId,
    String? drillId,
    required String questionId,
    Object? userResponse,
    bool? isCorrect,
    String? audioStorageKey,
    String? transcript,
    Map<String, dynamic>? aiEvaluation,
    required int durationSec,
  }) async {
    final attemptOid = ObjectId();
    final now = DateTime.now().toUtc();
    await _db.collection(MongoCollections.attempts).insertOne(<String, dynamic>{
      '_id': attemptOid,
      'userId': _tryOid(userId) ?? userId,
      'cohortId': _tryOid(cohortId),
      'drillId': _tryOid(drillId),
      'questionId': _tryOid(questionId) ?? questionId,
      'userResponse': userResponse,
      'isCorrect': isCorrect,
      'audioAssetId': null,
      'audioStorageKey': audioStorageKey,
      'transcript': transcript,
      'aiEvaluation': aiEvaluation,
      'lecturerOverride': null,
      'durationSec': durationSec,
      'createdAt': now,
    });

    final user = await findUserById(userId);
    final current = (user?['currentBand'] as num?)?.toDouble() ?? 4.0;
    var updatedBand = current;
    if (isCorrect == true) {
      updatedBand = min(6.0, ((current + 0.1) * 10).round() / 10.0);
    } else if (aiEvaluation != null && aiEvaluation['bandScore'] is num) {
      final aiBand = (aiEvaluation['bandScore'] as num).toDouble();
      updatedBand = (((current * 0.7) + (aiBand * 0.3)) * 10).round() / 10.0;
    }

    final userOid = _tryOid(userId);
    if (userOid != null && updatedBand != current) {
      await _db.collection(MongoCollections.users).updateOne(
            where.id(userOid),
            modify.set('currentBand', updatedBand),
          );
    }

    return <String, dynamic>{
      'attemptId': attemptOid.oid,
      'updatedCurrentBand': updatedBand,
      'createdAt': now.toIso8601String(),
    };
  }

  @override
  Future<Map<String, dynamic>> getUserStudySummary(String userId) async {
    final userOid = _tryOid(userId);
    if (userOid == null) {
      return <String, dynamic>{
        'todayMinutes': 0,
        'totalHours': 0.0,
        'streakDays': 1,
      };
    }
    final docs = await _db
        .collection(MongoCollections.attempts)
        .find(where.eq('userId', userOid))
        .toList();
    final totalSec = docs.fold<int>(
      0,
      (sum, d) => sum + ((d['durationSec'] as num?)?.toInt() ?? 0),
    );
    return <String, dynamic>{
      'todayMinutes': (totalSec / 60).ceil(),
      'totalHours': ((totalSec / 3600) * 10).round() / 10.0,
      'streakDays': docs.isEmpty ? 1 : min(30, docs.length + 1),
    };
  }

  @override
  Future<AiCreditConsumeResult> consumeAiCredit(String userId) async {
    final userOid = _tryOid(userId);
    if (userOid == null) return AiCreditConsumeResult.notFound();

    final col = _db.collection(MongoCollections.users);
    final updated = await col.findAndModify(
      query: <String, dynamic>{
        '_id': userOid,
        r'$expr': <String, dynamic>{
          r'$lt': <String>[r'$aiCredits.used', r'$aiCredits.limit'],
        },
      },
      update: <String, dynamic>{
        r'$inc': <String, dynamic>{'aiCredits.used': 1},
      },
      returnNew: true,
    );

    if (updated != null) {
      final normalized = _normalizeDoc(updated);
      final credits = normalized['aiCredits'] as Map<String, dynamic>? ??
          const <String, dynamic>{};
      return AiCreditConsumeResult.allowed(
        used: (credits['used'] as num?)?.toInt() ?? 0,
        limit: (credits['limit'] as num?)?.toInt() ?? 0,
        resetAt: credits['resetAt'] as String? ?? '2027-01-01T00:00:00Z',
      );
    }

    final existing = await findUserById(userId);
    if (existing == null) return AiCreditConsumeResult.notFound();
    final credits = existing['aiCredits'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    return AiCreditConsumeResult.exceeded(
      used: (credits['used'] as num?)?.toInt() ?? 0,
      limit: (credits['limit'] as num?)?.toInt() ?? 0,
      resetAt: credits['resetAt'] as String? ?? '2027-01-01T00:00:00Z',
    );
  }

  @override
  Future<Map<String, dynamic>> createLabHandoff({
    required String userId,
    String? drillId,
    required String mode,
  }) async {
    final code = (100000 + _rng.nextInt(900000)).toString();
    final expiresAt =
        DateTime.now().toUtc().add(const Duration(minutes: 10)).toIso8601String();
    final record = <String, dynamic>{
      'code': code,
      'status': 'active',
      'userId': userId,
      'drillId': drillId,
      'mode': mode,
      'expiresAt': expiresAt,
    };
    _labHandoffs[code] = record;
    return <String, dynamic>{
      'code': code,
      'status': 'active',
      'drillId': drillId,
      'mode': mode,
      'expiresAt': expiresAt,
    };
  }

  @override
  Future<Map<String, dynamic>?> claimLabHandoff(String code) async {
    final record = _labHandoffs[code];
    if (record == null) return null;
    final expiresAt = DateTime.tryParse(record['expiresAt'] as String? ?? '');
    if (expiresAt == null || DateTime.now().toUtc().isAfter(expiresAt)) {
      _labHandoffs.remove(code);
      return null;
    }
    return <String, dynamic>{
      'code': record['code'],
      'status': 'active',
      'drillId': record['drillId'],
      'mode': record['mode'],
      'expiresAt': record['expiresAt'],
    };
  }

  @override
  Future<Map<String, dynamic>?> getCohortAnalytics({
    String? cohortId,
    int days = 7,
    required String requestUserId,
    required String requestUserRole,
  }) async {
    var targetCohortId = cohortId;
    if (targetCohortId == null || targetCohortId.isEmpty) {
      final user = await findUserById(requestUserId);
      targetCohortId = user?['cohortId'] as String?;
    }
    if (targetCohortId == null) return null;
    final cohort = await getCohortById(targetCohortId);
    if (cohort == null) return null;

    final cohortOid = _tryOid(targetCohortId);
    final studentDocs = await _db
        .collection(MongoCollections.users)
        .find(where.eq('role', UserRoles.student).eq('cohortId', cohortOid))
        .toList();

    final avgBand = studentDocs.isEmpty
        ? 0.0
        : ((studentDocs.fold<double>(
                      0.0,
                      (sum, u) => sum + ((u['currentBand'] as num?)?.toDouble() ?? 0.0),
                    ) /
                    studentDocs.length) *
                10)
                .round() /
            10.0;

    final targetAchievedCount = studentDocs.where((u) {
      final current = (u['currentBand'] as num?)?.toDouble() ?? 0.0;
      final target = (u['targetBand'] as num?)?.toDouble() ?? 5.5;
      return current >= target && target > 0;
    }).length;
    final targetAchievedPercent = studentDocs.isEmpty
        ? 0.0
        : ((targetAchievedCount / studentDocs.length) * 1000).round() / 10.0;

    final attemptDocs = cohortOid == null
        ? <Map<String, dynamic>>[]
        : await _db
            .collection(MongoCollections.attempts)
            .find(where.eq('cohortId', cohortOid))
            .toList();

    final pendingAiReviews = attemptDocs
        .where((a) => a['aiEvaluation'] != null && a['lecturerOverride'] == null)
        .length;

    // Map questionId -> section & difficultyBand for real skill breakdown
    final questionIds = attemptDocs
        .map((a) => a['questionId'])
        .whereType<ObjectId>()
        .toSet()
        .toList();
    final questionMap = <String, Map<String, dynamic>>{};
    if (questionIds.isNotEmpty) {
      final qDocs = await _db
          .collection(MongoCollections.questions)
          .find(where.oneFrom('_id', questionIds))
          .toList();
      for (final q in qDocs) {
        final norm = _normalizeDoc(q);
        questionMap[norm['_id'] as String] = norm;
      }
    }

    final sectionSums = <String, double>{};
    final sectionCounts = <String, int>{};
    final dailySums = <String, double>{};
    final dailyCounts = <String, int>{};

    for (final rawAttempt in attemptDocs) {
      final a = _normalizeDoc(rawAttempt);
      final q = questionMap[a['questionId'] as String? ?? ''];
      final section = q?['section'] as String?;
      double? score;

      final override = a['lecturerOverride'] as Map<String, dynamic>?;
      final aiEval = a['aiEvaluation'] as Map<String, dynamic>?;
      if (override != null && override['bandScore'] is num) {
        score = (override['bandScore'] as num).toDouble();
      } else if (aiEval != null && aiEval['bandScore'] is num) {
        score = (aiEval['bandScore'] as num).toDouble();
      } else if (a['isCorrect'] is bool) {
        final diff = (q?['difficultyBand'] as num?)?.toDouble() ?? 4.5;
        score = (a['isCorrect'] as bool) ? diff : max(1.0, diff - 1.0);
      }

      if (score != null) {
        if (section != null) {
          sectionSums[section] = (sectionSums[section] ?? 0.0) + score;
          sectionCounts[section] = (sectionCounts[section] ?? 0) + 1;
        }
        final createdAt = a['createdAt'] as String? ?? '';
        if (createdAt.length >= 10) {
          final dayKey = createdAt.substring(0, 10);
          dailySums[dayKey] = (dailySums[dayKey] ?? 0.0) + score;
          dailyCounts[dayKey] = (dailyCounts[dayKey] ?? 0) + 1;
        }
      }
    }

    double skillAvg(String section) {
      final count = sectionCounts[section] ?? 0;
      if (count == 0) return avgBand;
      return ((sectionSums[section]! / count) * 10).round() / 10.0;
    }

    final now = DateTime.now().toUtc();
    final trendDays = min(days, 7);
    final trend = List<Map<String, dynamic>>.generate(trendDays, (i) {
      final day = now.subtract(Duration(days: trendDays - 1 - i));
      final dayKey = day.toIso8601String().substring(0, 10);
      final count = dailyCounts[dayKey] ?? 0;
      final dayAvg = count == 0
          ? avgBand
          : ((dailySums[dayKey]! / count) * 10).round() / 10.0;
      return <String, dynamic>{
        'date': dayKey,
        'averageBand': dayAvg,
      };
    });

    return <String, dynamic>{
      'cohortId': cohort['_id'],
      'cohortName': cohort['name'],
      'summary': <String, dynamic>{
        'activeStudents': studentDocs.length,
        'averageBand': avgBand,
        'targetAchievedPercent': targetAchievedPercent,
        'pendingAiReviews': pendingAiReviews,
      },
      'skillBreakdown': <String, dynamic>{
        'reading': skillAvg(QuestionSections.reading),
        'listening': skillAvg(QuestionSections.listening),
        'speaking': skillAvg(QuestionSections.speaking),
        'writing': skillAvg(QuestionSections.writing),
      },
      'bandTrend': trend,
    };
  }

  @override
  Future<PaginatedResult<Map<String, dynamic>>> listQuestions({
    String? section,
    String? subSkill,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final selector = where;
    if (section != null && section.isNotEmpty) selector.eq('section', section);
    if (subSkill != null && subSkill.isNotEmpty) {
      selector.eq('subSkill', subSkill);
    }
    if (status != null && status.isNotEmpty) selector.eq('status', status);
    if (search != null && search.trim().isNotEmpty) {
      selector.match('prompt', RegExp.escape(search.trim()), caseInsensitive: true);
    }
    final col = _db.collection(MongoCollections.questions);
    final total = await col.count(selector);
    final docs = await col
        .find(selector.skip((page - 1) * limit).limit(limit))
        .toList();

    return PaginatedResult<Map<String, dynamic>>(
      items: docs.map((d) => _formatAdminQuestion(_normalizeDoc(d))).toList(),
      page: page,
      limit: limit,
      total: total,
    );
  }

  @override
  Future<Map<String, dynamic>> createQuestion(Map<String, dynamic> data) async {
    final oid = ObjectId();
    final now = DateTime.now().toUtc();
    final doc = <String, dynamic>{
      '_id': oid,
      'section': data['section'],
      'subSkill': data['subSkill'],
      'difficultyBand': (data['difficultyBand'] as num).toDouble(),
      'prompt': data['prompt'],
      'passage': data['passage'],
      'mediaAssetId': _tryOid(data['mediaAssetId'] as String?),
      'options': data['options'] ?? <Object>[],
      'correctAnswer': data['correctAnswer'],
      'explanation': data['explanation'] ?? '',
      'rubricHint': data['rubricHint'],
      'status': data['status'] ?? ContentStatus.published,
      'version': 1,
      'updatedAt': now,
    };
    await _db.collection(MongoCollections.questions).insertOne(doc);
    return _formatAdminQuestion(_normalizeDoc(doc));
  }

  @override
  Future<Map<String, dynamic>?> updateQuestion(
    String id,
    Map<String, dynamic> patch,
  ) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final modifier = modify
        .inc('version', 1)
        .set('updatedAt', DateTime.now().toUtc());
    const editableFields = <String>{
      'section',
      'subSkill',
      'difficultyBand',
      'prompt',
      'passage',
      'options',
      'correctAnswer',
      'explanation',
      'rubricHint',
      'status',
    };
    for (final entry in patch.entries) {
      if (editableFields.contains(entry.key)) {
        modifier.set(
          entry.key,
          entry.key == 'difficultyBand' && entry.value is num
              ? (entry.value as num).toDouble()
              : entry.value,
        );
      }
    }
    final updated = await _db
        .collection(MongoCollections.questions)
        .findAndModify(
          query: <String, dynamic>{'_id': oid},
          update: modifier.map,
          returnNew: true,
        );
    return updated == null ? null : _formatAdminQuestion(_normalizeDoc(updated));
  }

  @override
  Future<Map<String, dynamic>?> archiveQuestion(String id) async {
    final oid = _tryOid(id);
    if (oid == null) return null;
    final now = DateTime.now().toUtc();
    final updated = await _db
        .collection(MongoCollections.questions)
        .findAndModify(
          query: <String, dynamic>{'_id': oid},
          update: modify
              .set('status', ContentStatus.archived)
              .set('updatedAt', now)
              .map,
          returnNew: true,
        );
    if (updated == null) return null;
    return <String, dynamic>{
      'id': oid.oid,
      'status': ContentStatus.archived,
      'updatedAt': now.toIso8601String(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getCohortExportRows({
    required String cohortId,
    DateTime? from,
    DateTime? to,
  }) async {
    final cohort = await getCohortById(cohortId);
    if (cohort == null) return <Map<String, dynamic>>[];
    final cohortOid = _tryOid(cohortId);
    final students = await _db
        .collection(MongoCollections.users)
        .find(where.eq('role', UserRoles.student).eq('cohortId', cohortOid))
        .toList();
    return students.map((raw) {
      final u = _normalizeDoc(raw);
      final credits = u['aiCredits'] as Map<String, dynamic>? ?? const <String, dynamic>{};
      return <String, dynamic>{
        'studentId': u['_id'],
        'name': u['name'],
        'email': u['email'],
        'cohortName': cohort['name'],
        'currentBand': u['currentBand'],
        'targetBand': u['targetBand'],
        'attemptCount': 0,
        'aiCreditsUsed': credits['used'] ?? 0,
        'aiCreditsLimit': credits['limit'] ?? 25,
      };
    }).toList();
  }

  Map<String, dynamic> _formatAdminQuestion(Map<String, dynamic> q) =>
      <String, dynamic>{
        'id': q['_id'],
        'section': q['section'],
        'subSkill': q['subSkill'],
        'difficultyBand': q['difficultyBand'],
        'prompt': q['prompt'],
        'passage': q['passage'],
        'mediaAssetId': q['mediaAssetId'],
        'options': q['options'] ?? const <Object>[],
        'correctAnswer': q['correctAnswer'],
        'explanation': q['explanation'],
        'rubricHint': q['rubricHint'],
        'status': q['status'],
        'version': q['version'] ?? 1,
        'updatedAt': q['updatedAt'],
      };
}
