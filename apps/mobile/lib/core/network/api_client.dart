import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/toefl_models.dart';
import '../storage/offline_cache_service.dart';

/// Structured error mapped from `/api/v1` envelope or network failure.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  factory ApiException.fromDio(DioException err) {
    final status = err.response?.statusCode;
    final data = err.response?.data;
    if (data is Map<String, dynamic>) {
      final errorObj = data['error'];
      if (errorObj is Map<String, dynamic>) {
        return ApiException(
          code: errorObj['code'] as String? ?? 'API_ERROR',
          message:
              errorObj['message'] as String? ??
              'Request failed (${status ?? 'unknown'}).',
          statusCode: status,
        );
      }
    }
    if (err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout) {
      return const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Cannot reach TOEFL server. Check API_BASE_URL or network.',
      );
    }
    return ApiException(
      code: 'API_ERROR',
      message: err.message ?? 'Unexpected network error.',
      statusCode: status,
    );
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// Dio client terhubung ke `/api/v1` (MongoDB backend) dengan dukungan JWT
/// dan semi-offline cache untuk paket drill yang sudah diunduh.
class ApiClient {
  static String get _defaultBaseUrl {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000/api/v1';
    }
    return 'http://localhost:4000/api/v1';
  }

  ApiClient({
    required OfflineCacheService cache,
    Dio? dio,
    this.onUnauthorized,
  }) : _cache = cache,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: _defaultBaseUrl,
               connectTimeout: const Duration(seconds: 5),
               receiveTimeout: const Duration(seconds: 8),
               headers: const {'Content-Type': 'application/json'},
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _cache.getAuthToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final isLoginCall = err.requestOptions.path.endsWith('/auth/google') ||
              err.requestOptions.path.endsWith('/auth/login');
          if (err.response?.statusCode == 401 && !isLoginCall) {
            await _cache.clearAuth();
            onUnauthorized?.call();
          }
          handler.next(err);
        },
      ),
    );
  }

  final Dio _dio;
  final OfflineCacheService _cache;
  final void Function()? onUnauthorized;

  Future<List<PublicCohortOption>> fetchPublicCohorts() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/cohorts/public');
      final data = response.data?['data'] as List<dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid cohorts response from server.',
        );
      }
      return data
          .map((e) => PublicCohortOption.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Authenticates via Google Sign-In (`POST /auth/google`) and persists session.
  Future<String> loginWithGoogle({
    String? idToken,
    String? accessToken,
  }) async {
    if ((idToken == null || idToken.isEmpty) &&
        (accessToken == null || accessToken.isEmpty)) {
      throw const ApiException(
        code: 'GOOGLE_TOKEN_MISSING',
        message: 'Google sign-in did not return an authentication token.',
      );
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/google',
        data: {
          if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'accessToken': accessToken,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      final token = data?['accessToken'] as String?;
      if (token == null || token.isEmpty) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Server did not return an access token.',
        );
      }
      final user = data?['user'] as Map<String, dynamic>?;
      final role = user?['role'] as String? ?? 'student';
      final email = user?['email'] as String?;
      final avatarUrl = user?['avatarUrl'] as String?;

      await _cache.setAuthToken(token);
      await _cache.setAuthRole(role);
      if (email != null && email.isNotEmpty) {
        await _cache.setAuthEmail(email);
      }
      await _cache.setAuthAvatarUrl(avatarUrl);
      return token;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> logout() => _cache.clearAuth();

  Future<UserProfile> fetchProfile() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/me');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid profile response from server.',
        );
      }
      return UserProfile.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updatePrivacyConsent({
    bool? voiceRetention,
    bool? campusAnalytics,
  }) async {
    try {
      await _dio.patch<Map<String, dynamic>>(
        '/me/privacy',
        data: {
          if (voiceRetention != null) 'voiceRetention': voiceRetention,
          if (campusAnalytics != null) 'campusAnalytics': campusAnalytics,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<DrillPack>> fetchDrills({String? section}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/drills',
        queryParameters: {
          if (section != null && section != 'all') 'section': section,
        },
      );
      final data = response.data?['data'] as List<dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid drills response from server.',
        );
      }
      return data
          .map((e) => DrillPack.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DrillPack> fetchDrillDetail(String id) async {
    final cached = _cache.getCachedDrillPack(id);
    try {
      final response = await _dio.get<Map<String, dynamic>>('/drills/$id');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid drill detail response from server.',
        );
      }
      return DrillPack.fromJson(data);
    } on DioException catch (e) {
      if (cached != null && cached.questions.isNotEmpty) {
        return cached;
      }
      throw ApiException.fromDio(e);
    }
  }

  Future<AttemptResult> submitAttempt({
    required String drillId,
    required String questionId,
    required String userResponse,
    required int durationSec,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/attempts',
        data: {
          'drillId': drillId,
          'questionId': questionId,
          'userResponse': userResponse,
          'durationSec': durationSec,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid attempt response from server.',
        );
      }
      return AttemptResult.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Resolves relative API media paths (e.g. `/api/v1/media/file?key=...`)
  /// against the configured API server origin.
  String resolveMediaUrl(String rawUrl) {
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final apiOrigin = Uri.parse(_dio.options.baseUrl).origin;
    if (rawUrl.startsWith('/')) {
      return '$apiOrigin$rawUrl';
    }
    return '$apiOrigin/$rawUrl';
  }

  /// Requests a presigned upload URL (`POST /media/presign`) and uploads raw
  /// audio bytes directly to Object Storage (S3/R2) or local API storage.
  Future<({String storageKey, String cdnUrl})> presignAndUploadAudio({
    required Uint8List bytes,
    String extension = 'wav',
    String contentType = 'audio/wav',
  }) async {
    try {
      final presignRes = await _dio.post<Map<String, dynamic>>(
        '/media/presign',
        data: {
          'extension': extension,
          'contentType': contentType,
        },
      );
      final data = presignRes.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid presign response from server.',
        );
      }

      final uploadUrl = data['uploadUrl'] as String? ?? '';
      final storageKey = data['storageKey'] as String? ?? '';
      final cdnUrl = data['cdnUrl'] as String? ?? '';
      final mode = data['mode'] as String? ?? 'local';
      final headers = (data['headers'] as Map<String, dynamic>? ?? const {})
          .map((k, v) => MapEntry(k, v.toString()));

      final resolvedUploadUrl = resolveMediaUrl(uploadUrl);
      if (mode == 's3') {
        // Direct PUT to S3/R2 without Authorization header (presigned query auth).
        await Dio().put<void>(
          resolvedUploadUrl,
          data: Stream.fromIterable(<List<int>>[bytes]),
          options: Options(
            headers: {
              ...headers,
              Headers.contentLengthHeader: bytes.length,
            },
          ),
        );
      } else {
        await _dio.put<void>(
          resolvedUploadUrl,
          data: bytes,
          options: Options(
            headers: {
              ...headers,
              'content-type': contentType,
            },
          ),
        );
      }

      return (storageKey: storageKey, cdnUrl: resolveMediaUrl(cdnUrl));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SpeakingDiagnostic> diagnoseSpeaking({
    required String questionId,
    required String drillId,
    required int durationSec,
    String? audioStorageKey,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/speak/diagnose',
        data: {
          'questionId': questionId,
          'drillId': drillId,
          'audioStorageKey':
              audioStorageKey ??
              'speaking/2026/12/rec_${DateTime.now().millisecondsSinceEpoch}.wav',
          'durationSec': durationSec,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid speaking diagnostic response from server.',
        );
      }
      return SpeakingDiagnostic.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<LabHandoffSession> createLabHandoff({
    required String drillId,
    String mode = 'full_mock',
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/lab-sync/handoff',
        data: {
          'action': 'create',
          'drillId': drillId,
          'mode': mode,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid lab handoff response from server.',
        );
      }
      return LabHandoffSession.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<CohortAnalytics> fetchCohortAnalytics() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/cohort/analytics');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid cohort analytics response from server.',
        );
      }
      return CohortAnalytics.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<LabHandoffSession> claimLabHandoff(String code) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/lab-sync/handoff',
        data: {
          'action': 'claim',
          'code': code.trim().toUpperCase(),
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid lab handoff claim response.',
        );
      }
      return LabHandoffSession.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<({List<AdminQuestionItem> items, int page, int total, int totalPages})>
      fetchAdminQuestions({
    String? section,
    String? status,
    String? search,
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/questions',
        queryParameters: {
          if (section != null && section != 'all') 'section': section,
          if (status != null && status != 'all') 'status': status,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final data = response.data?['data'] as List<dynamic>?;
      final meta = response.data?['meta'] as Map<String, dynamic>? ?? const {};
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid admin questions response.',
        );
      }
      final items = data
          .map((e) => AdminQuestionItem.fromJson(e as Map<String, dynamic>))
          .toList();
      return (
        items: items,
        page: (meta['page'] as num?)?.toInt() ?? page,
        total: (meta['total'] as num?)?.toInt() ?? items.length,
        totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminQuestionItem> createAdminQuestion(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/questions',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid create question response.',
        );
      }
      return AdminQuestionItem.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminQuestionItem> updateAdminQuestion(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/questions/$id',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid update question response.',
        );
      }
      return AdminQuestionItem.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> archiveAdminQuestion(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/admin/questions/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<DrillPack>> fetchAdminDrills() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/drills');
      final data = response.data?['data'] as List<dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid admin drills response.',
        );
      }
      return data
          .map((e) => DrillPack.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DrillPack> createAdminDrill(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/drills',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid create drill response.',
        );
      }
      return DrillPack.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DrillPack> updateAdminDrill(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/drills/$id',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ApiException(
          code: 'INVALID_RESPONSE',
          message: 'Invalid update drill response.',
        );
      }
      return DrillPack.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> archiveAdminDrill(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/admin/drills/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<String> exportCohortCsv(String cohortId) async {
    try {
      final response = await _dio.get<String>(
        '/admin/export',
        queryParameters: {'cohortId': cohortId, 'format': 'csv'},
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<AdminUserItem>> fetchAdminUsers({
    String? role,
    String? search,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/users',
        queryParameters: {
          if (role != null && role != 'all') 'role': role,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'limit': 50,
        },
      );
      final data = response.data?['data'] as List<dynamic>? ?? const [];
      return data
          .map((e) => AdminUserItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminUserItem> createAdminUser(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/users',
        data: payload,
      );
      return AdminUserItem.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminUserItem> inviteAdminUser({
    required String email,
    required String role,
    String? name,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/users/invite',
        data: {
          'email': email.trim(),
          'role': role,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        },
      );
      return AdminUserItem.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminUserItem> updateAdminUserRole({
    required String userId,
    required String role,
  }) {
    return updateAdminUser(userId, {'role': role});
  }

  Future<AdminUserItem> updateAdminUser(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/users/$id/role',
        data: payload,
      );
      return AdminUserItem.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteAdminUser(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/admin/users/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<AdminCohortItem>> fetchAdminCohorts() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/cohorts');
      final data = response.data?['data'] as List<dynamic>? ?? const [];
      return data
          .map((e) => AdminCohortItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminCohortItem> createAdminCohort(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/cohorts',
        data: payload,
      );
      return AdminCohortItem.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AdminCohortItem> updateAdminCohort(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/cohorts/$id',
        data: payload,
      );
      return AdminCohortItem.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> archiveAdminCohort(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/admin/cohorts/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<BandConfigModel> fetchBandConfig() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/band-config',
      );
      return BandConfigModel.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<BandConfigModel> updateBandConfig(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/band-config',
        data: payload,
      );
      return BandConfigModel.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
