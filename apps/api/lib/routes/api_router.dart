import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../db/mongo_schema.dart';
import '../middleware/ai_credit_guard.dart';
import '../middleware/auth_middleware.dart';
import '../repositories/toefl_repository.dart';
import '../services/media_storage_service.dart';
import '../utils/http_response.dart';
import '../utils/token_service.dart';

/// Builds the complete `/api/v1` router with auth, RBAC, and AI Credit Guard.
class ToeflApiRouter {
  ToeflApiRouter({
    required this.repository,
    required this.tokenService,
    MediaStorageService? mediaStorageService,
  })  : _aiCreditGuard = AiCreditGuardMiddleware(repository),
        _mediaStorage = mediaStorageService ??
            MediaStorageService(MediaStorageConfig.fromEnvironment());

  final ToeflRepository repository;
  final TokenService tokenService;
  final AiCreditGuardMiddleware _aiCreditGuard;
  final MediaStorageService _mediaStorage;

  Handler get handler {
    final router = Router();

    final auth = authMiddleware(tokenService);
    final staffOnly = requireRole(<String>[
      UserRoles.admin,
      UserRoles.lecturer,
    ]);

    // Health check
    router.get('/', _healthHandler);
    router.get('/api/v1/health', _healthHandler);

    // 4.1 Auth & Profile
    router.post('/api/v1/auth/login', _loginHandler);
    router.get('/api/v1/me', Pipeline().addMiddleware(auth).addHandler(_meHandler));
    router.patch(
      '/api/v1/me/privacy',
      Pipeline().addMiddleware(auth).addHandler(_updatePrivacyHandler),
    );

    // 4.2 Drills & Attempts
    router.get(
      '/api/v1/drills',
      Pipeline().addMiddleware(auth).addHandler(_listDrillsHandler),
    );
    router.get(
      '/api/v1/drills/<id>',
      Pipeline().addMiddleware(auth).addHandler(_getDrillHandler),
    );
    router.post(
      '/api/v1/attempts',
      Pipeline().addMiddleware(auth).addHandler(_createAttemptHandler),
    );

    // 4.3 AI Speaking (protected by AiCreditGuardMiddleware) & Lab Sync
    router.post(
      '/api/v1/speak/diagnose',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(_aiCreditGuard.middleware)
          .addHandler(_speakDiagnoseHandler),
    );
    router.post(
      '/api/v1/lab-sync/handoff',
      Pipeline().addMiddleware(auth).addHandler(_labHandoffHandler),
    );

    // Media Presign & Local Dev Upload/Playback
    router.post(
      '/api/v1/media/presign',
      Pipeline().addMiddleware(auth).addHandler(_mediaPresignHandler),
    );
    router.put(
      '/api/v1/media/upload',
      Pipeline().addMiddleware(auth).addHandler(_mediaLocalUploadHandler),
    );
    router.get('/api/v1/media/file', _mediaLocalServeHandler);

    // 4.4 Cohort Analytics
    router.get(
      '/api/v1/cohort/analytics',
      Pipeline().addMiddleware(auth).addHandler(_cohortAnalyticsHandler),
    );

    // 4.5 Admin Bank Soal & Export (lecturer | admin)
    router.get(
      '/api/v1/admin/questions',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(staffOnly)
          .addHandler(_adminListQuestionsHandler),
    );
    router.post(
      '/api/v1/admin/questions',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(staffOnly)
          .addHandler(_adminCreateQuestionHandler),
    );
    router.patch(
      '/api/v1/admin/questions/<id>',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(staffOnly)
          .addHandler(_adminUpdateQuestionHandler),
    );
    router.delete(
      '/api/v1/admin/questions/<id>',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(staffOnly)
          .addHandler(_adminDeleteQuestionHandler),
    );
    router.get(
      '/api/v1/admin/export',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(staffOnly)
          .addHandler(_adminExportHandler),
    );

    return router.call;
  }

  Response _healthHandler(Request request) {
    return ApiResponse.ok(<String, dynamic>{
      'status': 'ok',
      'service': 'toefl-api',
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<Response> _loginHandler(Request request) async {
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final email = (body['email'] as String?)?.trim() ?? '';
    final password = body['password'] as String? ?? '';
    if (email.isEmpty || password.isEmpty) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Email and password are required.',
      );
    }

    final user = await repository.findUserByEmail(email);
    if (user == null) {
      return ApiResponse.error(
        401,
        code: 'UNAUTHORIZED',
        message: 'Invalid email or password.',
      );
    }

    final storedHash = user['passwordHash'] as String? ?? '';
    if (!TokenService.verifyPassword(password, storedHash)) {
      return ApiResponse.error(
        401,
        code: 'UNAUTHORIZED',
        message: 'Invalid email or password.',
      );
    }

    final userId = user['_id'] as String;
    final role = user['role'] as String;
    final cohortId = user['cohortId'] as String?;
    final accessToken = tokenService.signToken(
      userId: userId,
      email: user['email'] as String,
      role: role,
      cohortId: cohortId,
    );

    return ApiResponse.ok(<String, dynamic>{
      'accessToken': accessToken,
      'expiresInSec': TokenService.defaultTtlSeconds,
      'user': <String, dynamic>{
        'id': userId,
        'name': user['name'],
        'email': user['email'],
        'role': role,
        'cohortId': cohortId,
      },
    });
  }

  Future<Response> _updatePrivacyHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }
    final voiceRetention = body['voiceRetention'] as bool?;
    final campusAnalytics = body['campusAnalytics'] as bool?;
    if (voiceRetention == null && campusAnalytics == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Provide voiceRetention or campusAnalytics boolean.',
      );
    }
    final updated = await repository.updateUserPrivacyConsent(
      userId: claims.userId,
      voiceRetention: voiceRetention,
      campusAnalytics: campusAnalytics,
    );
    if (updated == null) {
      return ApiResponse.error(404, code: 'NOT_FOUND', message: 'User not found.');
    }
    return ApiResponse.ok(updated);
  }

  Future<Response> _meHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final user = await repository.findUserById(claims.userId);
    if (user == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'User not found.',
      );
    }

    final cohortId = user['cohortId'] as String?;
    final cohort =
        cohortId != null ? await repository.getCohortById(cohortId) : null;
    final studySummary = await repository.getUserStudySummary(claims.userId);

    final targetBand = (user['targetBand'] as num?)?.toDouble() ?? 5.5;
    final currentBand = (user['currentBand'] as num?)?.toDouble() ?? 0.0;
    final bandGap = ((max(0.0, targetBand - currentBand)) * 10).round() / 10.0;

    final credits =
        user['aiCredits'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final used = (credits['used'] as num?)?.toInt() ?? 0;
    final limit = (credits['limit'] as num?)?.toInt() ?? 25;
    final resetAt = credits['resetAt'] as String? ?? '2027-01-01T00:00:00Z';

    final privacy = user['privacyConsent'] as Map<String, dynamic>? ??
        const <String, dynamic>{};

    return ApiResponse.ok(<String, dynamic>{
      'id': user['_id'],
      'name': user['name'],
      'email': user['email'],
      'role': user['role'],
      'cohort': cohort == null
          ? null
          : <String, dynamic>{
              'id': cohort['_id'],
              'name': cohort['name'],
              'institution': cohort['institution'],
            },
      'targetBand': targetBand,
      'currentBand': currentBand,
      'bandGap': bandGap,
      'studySummary': studySummary,
      'aiCredits': <String, dynamic>{
        'used': used,
        'limit': limit,
        'remaining': max(0, limit - used),
        'resetAt': resetAt,
      },
      'privacyConsent': <String, dynamic>{
        'voiceRetention': privacy['voiceRetention'] == true,
        'campusAnalytics': privacy['campusAnalytics'] == true,
      },
    });
  }

  Future<Response> _listDrillsHandler(Request request) async {
    final q = request.url.queryParameters;
    final section = q['section'];
    final type = q['type'];
    final offlineOnly = q['offlineOnly'] == 'true';
    final page = max(1, int.tryParse(q['page'] ?? '1') ?? 1);
    final limit = min(100, max(1, int.tryParse(q['limit'] ?? '20') ?? 20));

    final result = await repository.listDrills(
      section: section,
      type: type,
      offlineOnly: offlineOnly ? true : null,
      page: page,
      limit: limit,
    );

    return ApiResponse.ok(result.items, meta: result.toMeta());
  }

  Future<Response> _getDrillHandler(Request request) async {
    final id = request.params['id'] ?? '';
    final drill = await repository.getDrillWithQuestions(id);
    if (drill == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Drill "$id" not found.',
      );
    }
    return ApiResponse.ok(drill);
  }

  Future<Response> _createAttemptHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final questionId = (body['questionId'] as String?)?.trim() ?? '';
    if (questionId.isEmpty) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'questionId is required.',
      );
    }

    final question = await repository.findQuestionById(questionId);
    if (question == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Question "$questionId" not found.',
      );
    }

    final userResponse = body['userResponse'];
    final correctAnswer = question['correctAnswer'];
    bool? isCorrect;
    if (correctAnswer != null) {
      isCorrect = _compareAnswer(userResponse, correctAnswer);
    }

    final durationSec = max(0, (body['durationSec'] as num?)?.toInt() ?? 0);
    final created = await repository.createAttempt(
      userId: claims.userId,
      cohortId: claims.cohortId,
      drillId: body['drillId'] as String?,
      questionId: questionId,
      userResponse: userResponse,
      isCorrect: isCorrect,
      durationSec: durationSec,
    );

    return ApiResponse.created(<String, dynamic>{
      'attemptId': created['attemptId'],
      'isCorrect': isCorrect,
      'correctAnswer': correctAnswer,
      'explanation': question['explanation'],
      'updatedCurrentBand': created['updatedCurrentBand'],
    });
  }

  Future<Response> _speakDiagnoseHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final creditResult = getAiCreditResult(request)!;
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final questionId = (body['questionId'] as String?)?.trim() ?? '';
    final audioStorageKey = (body['audioStorageKey'] as String?)?.trim() ?? '';
    if (questionId.isEmpty || audioStorageKey.isEmpty) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'questionId and audioStorageKey are required.',
      );
    }

    final durationSec = max(1, (body['durationSec'] as num?)?.toInt() ?? 45);
    final evaluation = _evaluateSpeakingStub(
      audioStorageKey: audioStorageKey,
      durationSec: durationSec,
    );
    final transcript = evaluation['transcript'] as String;
    final aiEval = evaluation['aiEvaluation'] as Map<String, dynamic>;

    final created = await repository.createAttempt(
      userId: claims.userId,
      cohortId: claims.cohortId,
      drillId: body['drillId'] as String?,
      questionId: questionId,
      audioStorageKey: audioStorageKey,
      transcript: transcript,
      aiEvaluation: aiEval,
      durationSec: durationSec,
    );

    return ApiResponse.ok(<String, dynamic>{
      'attemptId': created['attemptId'],
      'transcript': transcript,
      'bandScore': aiEval['bandScore'],
      'pronunciation': aiEval['pronunciation'],
      'coherence': aiEval['coherence'],
      'lexicalResource': aiEval['lexicalResource'],
      'fillerCount': aiEval['fillerCount'],
      'remainingCredits': creditResult.remaining,
      'aiEvaluation': aiEval,
      'aiCredits': <String, dynamic>{
        'used': creditResult.used,
        'limit': creditResult.limit,
        'remaining': creditResult.remaining,
      },
    });
  }

  Future<Response> _labHandoffHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final action = (body['action'] as String?)?.trim() ?? 'create';
    if (action == 'claim') {
      final code = (body['code'] as String?)?.trim() ?? '';
      if (code.isEmpty) {
        return ApiResponse.error(
          400,
          code: 'VALIDATION_ERROR',
          message: 'code is required for claim action.',
        );
      }
      final handoff = await repository.claimLabHandoff(code);
      if (handoff == null) {
        return ApiResponse.error(
          404,
          code: 'NOT_FOUND',
          message: 'Lab handoff code "$code" not found or expired.',
        );
      }
      return ApiResponse.ok(handoff);
    }

    final mode = (body['mode'] as String?)?.trim() ?? 'full_mock';
    final handoff = await repository.createLabHandoff(
      userId: claims.userId,
      drillId: body['drillId'] as String?,
      mode: mode,
    );
    return ApiResponse.ok(handoff);
  }

  Future<Response> _cohortAnalyticsHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final q = request.url.queryParameters;
    final cohortId = q['cohortId'];
    final days = min(90, max(1, int.tryParse(q['days'] ?? '7') ?? 7));

    final analytics = await repository.getCohortAnalytics(
      cohortId: cohortId,
      days: days,
      requestUserId: claims.userId,
      requestUserRole: claims.role,
    );
    if (analytics == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Cohort not found.',
      );
    }
    return ApiResponse.ok(analytics);
  }

  Future<Response> _adminListQuestionsHandler(Request request) async {
    final q = request.url.queryParameters;
    final page = max(1, int.tryParse(q['page'] ?? '1') ?? 1);
    final limit = min(100, max(1, int.tryParse(q['limit'] ?? '20') ?? 20));

    final result = await repository.listQuestions(
      section: q['section'],
      subSkill: q['subSkill'],
      status: q['status'],
      search: q['search'],
      page: page,
      limit: limit,
    );
    return ApiResponse.ok(result.items, meta: result.toMeta());
  }

  Future<Response> _adminCreateQuestionHandler(Request request) async {
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final section = (body['section'] as String?)?.trim() ?? '';
    final subSkill = (body['subSkill'] as String?)?.trim() ?? '';
    final prompt = (body['prompt'] as String?)?.trim() ?? '';
    final difficulty = body['difficultyBand'];
    if (section.isEmpty ||
        subSkill.isEmpty ||
        prompt.isEmpty ||
        difficulty is! num) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message:
            'section, subSkill, difficultyBand, and prompt are required.',
      );
    }

    final created = await repository.createQuestion(body);
    return ApiResponse.created(created);
  }

  Future<Response> _adminUpdateQuestionHandler(Request request) async {
    final id = request.params['id'] ?? '';
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final updated = await repository.updateQuestion(id, body);
    if (updated == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Question "$id" not found.',
      );
    }
    return ApiResponse.ok(updated);
  }

  Future<Response> _adminDeleteQuestionHandler(Request request) async {
    final id = request.params['id'] ?? '';
    final archived = await repository.archiveQuestion(id);
    if (archived == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Question "$id" not found.',
      );
    }
    return ApiResponse.ok(archived);
  }

  Future<Response> _adminExportHandler(Request request) async {
    final q = request.url.queryParameters;
    final cohortId = q['cohortId']?.trim() ?? '';
    if (cohortId.isEmpty) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Query parameter cohortId is required.',
      );
    }

    final cohort = await repository.getCohortById(cohortId);
    if (cohort == null) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Cohort "$cohortId" not found.',
      );
    }

    final format = (q['format'] ?? 'csv').toLowerCase();
    if (format != 'csv') {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Only format=csv is currently supported.',
      );
    }

    final from = q['from'] != null ? DateTime.tryParse(q['from']!) : null;
    final to = q['to'] != null ? DateTime.tryParse(q['to']!) : null;
    final rows = await repository.getCohortExportRows(
      cohortId: cohortId,
      from: from,
      to: to,
    );

    final buffer = StringBuffer()
      ..writeln(
        'studentId,name,email,cohortName,currentBand,targetBand,attemptCount,aiCreditsUsed,aiCreditsLimit',
      );
    for (final r in rows) {
      buffer.writeln(
        <Object?>[
          r['studentId'],
          r['name'],
          r['email'],
          r['cohortName'],
          r['currentBand'],
          r['targetBand'],
          r['attemptCount'],
          r['aiCreditsUsed'],
          r['aiCreditsLimit'],
        ].map(_csvEscape).join(','),
      );
    }

    return Response(
      200,
      headers: const <String, String>{
        'content-type': 'text/csv; charset=utf-8',
        'content-disposition':
            'attachment; filename="toefl-cohort-report.csv"',
      },
      body: buffer.toString(),
    );
  }

  Future<Response> _mediaPresignHandler(Request request) async {
    final claims = getAuthClaims(request)!;
    final body = await _readJsonBody(request);
    if (body == null) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Request body must be a valid JSON object.',
      );
    }

    final ext = (body['extension'] as String?)?.trim().toLowerCase() ?? 'm4a';
    final contentType =
        (body['contentType'] as String?)?.trim() ?? 'audio/mp4';
    final storageKey = _mediaStorage.buildSpeakingStorageKey(
      userId: claims.userId,
      extension: ext,
    );

    final hasS3Creds = _mediaStorage.config.accessKeyId.isNotEmpty &&
        _mediaStorage.config.secretAccessKey.isNotEmpty;

    if (hasS3Creds) {
      final presigned = _mediaStorage.generatePresignedPutUrl(
        storageKey: storageKey,
        contentType: contentType,
      );
      return ApiResponse.ok(<String, dynamic>{
        'mode': 's3',
        'uploadUrl': presigned.url,
        'method': presigned.method,
        'storageKey': presigned.storageKey,
        'cdnUrl': _mediaStorage.buildPublicUrl(presigned.storageKey),
        'headers': presigned.headers,
        'expiresAt': presigned.expiresAt.toUtc().toIso8601String(),
      });
    }

    final encodedKey = Uri.encodeQueryComponent(storageKey);
    return ApiResponse.ok(<String, dynamic>{
      'mode': 'local',
      'uploadUrl': '/api/v1/media/upload?key=$encodedKey',
      'method': 'PUT',
      'storageKey': storageKey,
      'cdnUrl': '/api/v1/media/file?key=$encodedKey',
      'headers': <String, String>{'content-type': contentType},
      'expiresAt': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 15))
          .toIso8601String(),
    });
  }

  Future<Response> _mediaLocalUploadHandler(Request request) async {
    final key = request.url.queryParameters['key']?.trim() ?? '';
    if (key.isEmpty || key.contains('..')) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Valid storage key is required.',
      );
    }

    final chunks = <int>[];
    await for (final chunk in request.read()) {
      chunks.addAll(chunk);
    }
    if (chunks.isEmpty) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Empty audio payload.',
      );
    }

    final file = File('.local_media/$key');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(chunks, flush: true);

    return ApiResponse.ok(<String, dynamic>{
      'storageKey': key,
      'sizeBytes': chunks.length,
      'cdnUrl': '/api/v1/media/file?key=${Uri.encodeQueryComponent(key)}',
    });
  }

  Future<Response> _mediaLocalServeHandler(Request request) async {
    final key = request.url.queryParameters['key']?.trim() ?? '';
    if (key.isEmpty || key.contains('..')) {
      return ApiResponse.error(
        400,
        code: 'VALIDATION_ERROR',
        message: 'Valid storage key is required.',
      );
    }
    final file = File('.local_media/$key');
    if (!await file.exists()) {
      return ApiResponse.error(
        404,
        code: 'NOT_FOUND',
        message: 'Media asset not found.',
      );
    }
    final lower = key.toLowerCase();
    final contentType = lower.endsWith('.wav')
        ? 'audio/wav'
        : lower.endsWith('.webm')
            ? 'audio/webm'
            : lower.endsWith('.mp3')
                ? 'audio/mpeg'
                : 'audio/mp4';
    return Response.ok(
      await file.readAsBytes(),
      headers: <String, String>{'content-type': contentType},
    );
  }

  Future<Map<String, dynamic>?> _readJsonBody(Request request) async {
    try {
      final raw = await request.readAsString();
      if (raw.trim().isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  bool _compareAnswer(Object? userResponse, Object? correctAnswer) {
    if (userResponse == null || correctAnswer == null) return false;
    if (userResponse is String && correctAnswer is String) {
      return userResponse.trim().toLowerCase() ==
          correctAnswer.trim().toLowerCase();
    }
    return jsonEncode(userResponse) == jsonEncode(correctAnswer);
  }

  Map<String, dynamic> _evaluateSpeakingStub({
    required String audioStorageKey,
    required int durationSec,
  }) {
    final seed = audioStorageKey.codeUnits.fold<int>(0, (a, b) => a + b);
    final bandOptions = <double>[4.0, 4.5, 5.0, 5.5];
    final bandScore = bandOptions[seed % bandOptions.length];
    final pronunciation = 76 + (seed % 18);
    final coherence = 74 + ((seed + durationSec) % 20);
    final lexicalResource = 72 + ((seed * 3) % 20);
    final fillerCount = 1 + (seed % 4);

    return <String, dynamic>{
      'transcript':
          'The speaker explains the main academic concept clearly and supports it with relevant examples from the lecture.',
      'aiEvaluation': <String, dynamic>{
        'bandScore': bandScore,
        'pronunciation': pronunciation,
        'coherence': coherence,
        'lexicalResource': lexicalResource,
        'fillerCount': fillerCount,
        'feedback':
            'Clear main idea and logical transitions; reduce brief pauses between supporting examples.',
      },
    };
  }

  String _csvEscape(Object? value) {
    final str = (value ?? '').toString();
    if (str.contains(',') || str.contains('"') || str.contains('\n')) {
      return '"${str.replaceAll('"', '""')}"';
    }
    return str;
  }
}
