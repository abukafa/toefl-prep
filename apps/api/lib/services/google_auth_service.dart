import 'dart:convert';
import 'dart:io';

import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http;

/// Configuration for Google OAuth / ID token verification.
class GoogleAuthConfig {
  const GoogleAuthConfig({this.clientId = ''});

  final String clientId;

  /// Loads `GOOGLE_CLIENT_ID` from [DotEnv] and/or [Platform.environment].
  factory GoogleAuthConfig.fromEnvironment([DotEnv? env]) {
    final fromDotEnv = env?['GOOGLE_CLIENT_ID'];
    if (fromDotEnv != null && fromDotEnv.trim().isNotEmpty) {
      return GoogleAuthConfig(clientId: fromDotEnv.trim());
    }
    final fromPlatform = (Platform.environment['GOOGLE_CLIENT_ID'] ?? '').trim();
    return GoogleAuthConfig(clientId: fromPlatform);
  }
}

/// Verified user profile extracted from a Google ID token or access token.
class GoogleUserInfo {
  const GoogleUserInfo({
    required this.sub,
    required this.email,
    required this.name,
    this.pictureUrl,
    required this.emailVerified,
  });

  final String sub;
  final String email;
  final String name;
  final String? pictureUrl;
  final bool emailVerified;
}

/// Thrown when Google token verification fails.
class GoogleAuthException implements Exception {
  const GoogleAuthException(
    this.message, {
    this.code = 'UNAUTHORIZED',
    this.statusCode = 401,
  });

  final String message;
  final String code;
  final int statusCode;

  @override
  String toString() => 'GoogleAuthException($statusCode, $code): $message';
}

/// Verifies Google Sign-In tokens against Google's OAuth2 endpoints.
class GoogleAuthService {
  GoogleAuthService({
    required this.config,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final GoogleAuthConfig config;
  final http.Client _http;

  /// Verifies either an `idToken` (via `tokeninfo`) or an `accessToken`
  /// (via `userinfo`, used as Flutter Web GIS fallback).
  Future<GoogleUserInfo> verifyToken({
    String? idToken,
    String? accessToken,
  }) async {
    final trimmedId = idToken?.trim() ?? '';
    final trimmedAccess = accessToken?.trim() ?? '';

    if (trimmedId.isEmpty && trimmedAccess.isEmpty) {
      throw const GoogleAuthException(
        'Either idToken or accessToken is required.',
        code: 'VALIDATION_ERROR',
        statusCode: 400,
      );
    }

    if (trimmedId.isNotEmpty) {
      return _verifyIdToken(trimmedId);
    }
    return _verifyAccessToken(trimmedAccess);
  }

  Future<GoogleUserInfo> _verifyIdToken(String idToken) async {
    final uri = Uri.https(
      'oauth2.googleapis.com',
      '/tokeninfo',
      <String, String>{'id_token': idToken},
    );
    final http.Response res;
    try {
      res = await _http.get(uri);
    } catch (e) {
      throw GoogleAuthException('Failed to contact Google tokeninfo: $e');
    }

    if (res.statusCode != 200) {
      throw const GoogleAuthException('Invalid or expired Google ID token.');
    }

    final Map<String, dynamic> payload;
    try {
      payload = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw const GoogleAuthException('Malformed response from Google tokeninfo.');
    }

    if (config.clientId.isNotEmpty) {
      final aud = (payload['aud'] as String?)?.trim() ?? '';
      if (aud != config.clientId) {
        throw const GoogleAuthException('Google token audience mismatch.');
      }
    }

    final emailVerifiedRaw = payload['email_verified'];
    final emailVerified =
        emailVerifiedRaw == true || emailVerifiedRaw == 'true';
    if (!emailVerified) {
      throw const GoogleAuthException('Google email is not verified.');
    }

    return _buildUserInfo(payload, emailVerified: emailVerified);
  }

  Future<GoogleUserInfo> _verifyAccessToken(String accessToken) async {
    final uri = Uri.https('www.googleapis.com', '/oauth2/v3/userinfo');
    final http.Response res;
    try {
      res = await _http.get(
        uri,
        headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      );
    } catch (e) {
      throw GoogleAuthException('Failed to contact Google userinfo: $e');
    }

    if (res.statusCode != 200) {
      throw const GoogleAuthException('Invalid or expired Google access token.');
    }

    final Map<String, dynamic> payload;
    try {
      payload = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw const GoogleAuthException('Malformed response from Google userinfo.');
    }

    final emailVerifiedRaw = payload['email_verified'];
    final emailVerified =
        emailVerifiedRaw == true || emailVerifiedRaw == 'true';
    if (!emailVerified) {
      throw const GoogleAuthException('Google email is not verified.');
    }

    return _buildUserInfo(payload, emailVerified: emailVerified);
  }

  GoogleUserInfo _buildUserInfo(
    Map<String, dynamic> payload, {
    required bool emailVerified,
  }) {
    final sub = (payload['sub'] as String?)?.trim() ?? '';
    final email = (payload['email'] as String?)?.trim().toLowerCase() ?? '';
    if (sub.isEmpty || email.isEmpty) {
      throw const GoogleAuthException(
        'Google token missing required sub or email claim.',
      );
    }
    final rawName = (payload['name'] as String?)?.trim() ?? '';
    final name = rawName.isNotEmpty ? rawName : email.split('@').first;
    final picture = (payload['picture'] as String?)?.trim();

    return GoogleUserInfo(
      sub: sub,
      email: email,
      name: name,
      pictureUrl: (picture != null && picture.isNotEmpty) ? picture : null,
      emailVerified: emailVerified,
    );
  }
}
