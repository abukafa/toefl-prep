import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Verified claims extracted from an HMAC-SHA256 bearer token.
class AuthClaims {
  const AuthClaims({
    required this.userId,
    required this.email,
    required this.role,
    required this.cohortId,
    required this.exp,
  });

  final String userId;
  final String email;
  final String role;
  final String? cohortId;
  final int exp;
}

/// Signs and verifies stateless HMAC-SHA256 JWT-style bearer tokens.
class TokenService {
  TokenService({String? secret})
      : _secretBytes = utf8.encode(
          (secret != null && secret.isNotEmpty)
              ? secret
              : 'toefl-dev-hmac-secret-2026',
        );

  final List<int> _secretBytes;

  static const int defaultTtlSeconds = 86400;

  /// Placeholder hash present in `scripts/seed_mvp.json` for demo accounts.
  static const String demoSeedPlaceholderHash =
      '8f4e2c1b9a0d7e6f5c4b3a291807f6e5d4c3b2a1908f7e6d5c4b3a291807f6e5';

  String signToken({
    required String userId,
    required String email,
    required String role,
    required String? cohortId,
    int ttlSeconds = defaultTtlSeconds,
  }) {
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final header = _b64UrlEncode(
      utf8.encode(jsonEncode(<String, String>{'alg': 'HS256', 'typ': 'JWT'})),
    );
    final payload = _b64UrlEncode(
      utf8.encode(
        jsonEncode(<String, dynamic>{
          'sub': userId,
          'email': email,
          'role': role,
          'cohortId': cohortId,
          'iat': nowSec,
          'exp': nowSec + ttlSeconds,
        }),
      ),
    );
    final signingInput = '$header.$payload';
    final sig = _signHmac(signingInput);
    return '$signingInput.$sig';
  }

  AuthClaims? verifyToken(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;

    final signingInput = '${parts[0]}.${parts[1]}';
    final expectedSig = _signHmac(signingInput);
    if (!_constantTimeEquals(parts[2], expectedSig)) return null;

    try {
      final payloadJson =
          jsonDecode(utf8.decode(_b64UrlDecode(parts[1]))) as Map<String, dynamic>;
      final exp = (payloadJson['exp'] as num?)?.toInt();
      final userId = payloadJson['sub'] as String?;
      final email = payloadJson['email'] as String?;
      final role = payloadJson['role'] as String?;
      final cohortId = payloadJson['cohortId'] as String?;
      if (exp == null || userId == null || email == null || role == null) {
        return null;
      }
      final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      if (nowSec >= exp) return null;

      return AuthClaims(
        userId: userId,
        email: email,
        role: role,
        cohortId: cohortId,
        exp: exp,
      );
    } catch (_) {
      return null;
    }
  }

  static String hashPassword(String plaintext) {
    return sha256.convert(utf8.encode(plaintext)).toString();
  }

  static bool verifyPassword(String plaintext, String storedHash) {
    final candidateHash = hashPassword(plaintext);
    if (_constantTimeEquals(candidateHash, storedHash)) return true;
    // Support demo seed users whose passwordHash is the documented placeholder.
    if (storedHash == demoSeedPlaceholderHash && plaintext == 'ToeflDemo2026!') {
      return true;
    }
    return false;
  }

  String _signHmac(String input) {
    final hmac = Hmac(sha256, _secretBytes);
    final digest = hmac.convert(utf8.encode(input));
    return _b64UrlEncode(digest.bytes);
  }

  static String _b64UrlEncode(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static List<int> _b64UrlDecode(String input) {
    final normalized = base64Url.normalize(input);
    return base64Url.decode(normalized);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
