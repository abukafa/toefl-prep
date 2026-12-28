import 'package:shelf/shelf.dart';

import '../utils/http_response.dart';
import '../utils/token_service.dart';

const String _authContextKey = 'authUser';

/// Extracts verified [AuthClaims] attached by [authMiddleware].
AuthClaims? getAuthClaims(Request request) {
  final value = request.context[_authContextKey];
  return value is AuthClaims ? value : null;
}

/// Verifies the `Authorization: Bearer <token>` header using HMAC-SHA256.
Middleware authMiddleware(TokenService tokenService) {
  return (Handler innerHandler) {
    return (Request request) {
      final authHeader = request.headers['authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return ApiResponse.error(
          401,
          code: 'UNAUTHORIZED',
          message: 'Missing or invalid Authorization Bearer header.',
        );
      }

      final token = authHeader.substring('Bearer '.length).trim();
      final claims = tokenService.verifyToken(token);
      if (claims == null) {
        return ApiResponse.error(
          401,
          code: 'UNAUTHORIZED',
          message: 'Invalid or expired access token.',
        );
      }

      final updatedRequest = request.change(
        context: <String, Object>{
          ...request.context,
          _authContextKey: claims,
        },
      );
      return innerHandler(updatedRequest);
    };
  };
}

/// Enforces RBAC role membership on protected routes.
Middleware requireRole(List<String> allowedRoles) {
  final allowedSet = allowedRoles.toSet();
  return (Handler innerHandler) {
    return (Request request) {
      final claims = getAuthClaims(request);
      if (claims == null) {
        return ApiResponse.error(
          401,
          code: 'UNAUTHORIZED',
          message: 'Authentication required.',
        );
      }
      if (!allowedSet.contains(claims.role)) {
        return ApiResponse.error(
          403,
          code: 'FORBIDDEN',
          message: 'Role "${claims.role}" is not permitted to access this resource.',
        );
      }
      return innerHandler(request);
    };
  };
}
