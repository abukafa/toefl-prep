import 'package:shelf/shelf.dart';

import '../repositories/toefl_repository.dart';
import '../utils/http_response.dart';
import 'auth_middleware.dart';

const String _aiCreditContextKey = 'aiCreditResult';

/// Extracts the [AiCreditConsumeResult] attached by [AiCreditGuardMiddleware].
AiCreditConsumeResult? getAiCreditResult(Request request) {
  final value = request.context[_aiCreditContextKey];
  return value is AiCreditConsumeResult ? value : null;
}

/// Mandatory guard that checks and atomically deducts `aiCredits.used`
/// before any ASR/LLM diagnostic service is invoked.
class AiCreditGuardMiddleware {
  const AiCreditGuardMiddleware(this.repository);

  final ToeflRepository repository;

  Middleware get middleware {
    return (Handler innerHandler) {
      return (Request request) async {
        final claims = getAuthClaims(request);
        if (claims == null) {
          return ApiResponse.error(
            401,
            code: 'UNAUTHORIZED',
            message: 'Authentication required before AI credit check.',
          );
        }

        final result = await repository.consumeAiCredit(claims.userId);
        if (result.userNotFound) {
          return ApiResponse.error(
            401,
            code: 'UNAUTHORIZED',
            message: 'Authenticated user no longer exists.',
          );
        }

        if (!result.allowed) {
          return ApiResponse.error(
            402,
            code: 'AI_QUOTA_EXCEEDED',
            message: 'AI diagnostic credits exhausted for this period.',
            details: <String, dynamic>{
              'used': result.used,
              'limit': result.limit,
              'resetAt': result.resetAt,
            },
          );
        }

        final updatedRequest = request.change(
          context: <String, Object>{
            ...request.context,
            _aiCreditContextKey: result,
          },
        );
        return innerHandler(updatedRequest);
      };
    };
  }
}
