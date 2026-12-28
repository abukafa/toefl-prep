import 'package:shelf/shelf.dart';

import 'repositories/toefl_repository.dart';
import 'routes/api_router.dart';
import 'services/ai_speaking_service.dart';
import 'services/google_auth_service.dart';
import 'services/media_storage_service.dart';
import 'utils/http_response.dart';
import 'utils/token_service.dart';

const Map<String, String> _corsHeaders = <String, String>{
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
  'access-control-allow-headers': 'Origin, Content-Type, Authorization',
};

/// CORS middleware supporting browser preflight `OPTIONS` requests.
Middleware corsMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response(204, headers: _corsHeaders);
      }
      final response = await innerHandler(request);
      return response.change(headers: _corsHeaders);
    };
  };
}

/// Catches unhandled exceptions and converts 404s to the standard JSON envelope.
Middleware jsonEnvelopeErrorMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      try {
        final response = await innerHandler(request);
        if (response.statusCode == 404 &&
            response.headers['content-type']?.contains('application/json') !=
                true) {
          return ApiResponse.error(
            404,
            code: 'NOT_FOUND',
            message: 'Route "${request.method} /${request.url.path}" not found.',
          );
        }
        return response;
      } catch (e) {
        return ApiResponse.error(
          500,
          code: 'INTERNAL_ERROR',
          message: 'An unexpected internal error occurred.',
          details: <String, dynamic>{'reason': e.toString()},
        );
      }
    };
  };
}

/// Builds the complete Shelf [Handler] for the TOEFL REST API.
Handler buildToeflApp({
  required ToeflRepository repository,
  TokenService? tokenService,
  MediaStorageService? mediaStorageService,
  AiSpeakingService? aiSpeakingService,
  GoogleAuthService? googleAuthService,
  bool enableRequestLogging = false,
}) {
  final tokens = tokenService ?? TokenService();
  final apiRouter = ToeflApiRouter(
    repository: repository,
    tokenService: tokens,
    mediaStorageService: mediaStorageService,
    aiSpeakingService: aiSpeakingService,
    googleAuthService: googleAuthService,
  );

  var pipeline = const Pipeline();
  if (enableRequestLogging) {
    pipeline = pipeline.addMiddleware(logRequests());
  }
  return pipeline
      .addMiddleware(corsMiddleware())
      .addMiddleware(jsonEnvelopeErrorMiddleware())
      .addHandler(apiRouter.handler);
}
