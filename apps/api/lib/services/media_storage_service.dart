import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Configuration for S3-compatible Object Storage (AWS S3, Cloudflare R2, MinIO).
class MediaStorageConfig {
  const MediaStorageConfig({
    required this.endpoint,
    required this.region,
    required this.bucket,
    required this.accessKeyId,
    required this.secretAccessKey,
    this.cdnBaseUrl,
    this.usePathStyle = true,
  });

  /// Base endpoint URL, e.g. `https://<account>.r2.cloudflarestorage.com` or `http://localhost:9000`.
  final String endpoint;

  /// Signing region, e.g. `auto` (R2) or `us-east-1` (S3/MinIO).
  final String region;

  /// Target bucket name, e.g. `toefl-media`.
  final String bucket;

  final String accessKeyId;
  final String secretAccessKey;

  /// Optional public CDN base URL for read delivery, e.g. `https://cdn.toefly.ac.id`.
  final String? cdnBaseUrl;

  /// Whether to address the bucket via path (`endpoint/bucket/key`) vs virtual host (`bucket.endpoint/key`).
  final bool usePathStyle;

  factory MediaStorageConfig.fromEnvironment([Map<String, String>? env]) {
    final source = env ?? Platform.environment;
    final endpoint = source['S3_ENDPOINT'] ?? 'http://localhost:9000';
    final region = source['S3_REGION'] ?? 'us-east-1';
    final bucket = source['S3_BUCKET'] ?? 'toefl-media';
    final accessKeyId = source['S3_ACCESS_KEY_ID'] ?? '';
    final secretAccessKey = source['S3_SECRET_ACCESS_KEY'] ?? '';
    final cdnBaseUrl = source['S3_CDN_BASE_URL'];
    final usePathStyle =
        (source['S3_USE_PATH_STYLE'] ?? 'true').toLowerCase() != 'false';

    return MediaStorageConfig(
      endpoint: endpoint,
      region: region,
      bucket: bucket,
      accessKeyId: accessKeyId,
      secretAccessKey: secretAccessKey,
      cdnBaseUrl: (cdnBaseUrl == null || cdnBaseUrl.trim().isEmpty)
          ? null
          : cdnBaseUrl.trim(),
      usePathStyle: usePathStyle,
    );
  }
}

/// Result of generating a presigned Object Storage URL.
class PresignedMediaUrl {
  const PresignedMediaUrl({
    required this.url,
    required this.storageKey,
    required this.method,
    required this.expiresAt,
    required this.headers,
  });

  final String url;
  final String storageKey;
  final String method;
  final DateTime expiresAt;
  final Map<String, String> headers;
}

/// Generates AWS SigV4 presigned URLs for S3, Cloudflare R2, and MinIO.
///
/// Binary audio/video/image files are stored in Object Storage only;
/// MongoDB `media_assets` stores metadata and `storageKey` / `cdnUrl`.
class MediaStorageService {
  MediaStorageService(this.config);

  final MediaStorageConfig config;

  static const int _maxPresignSeconds = 7 * 24 * 60 * 60; // AWS SigV4 max 7 days

  /// Builds a deterministic-prefix storage key for student speaking recordings,
  /// e.g. `speaking/2026/12/u001_1766900000.m4a`.
  String buildSpeakingStorageKey({
    required String userId,
    String extension = 'm4a',
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toUtc();
    final year = ts.year.toString().padLeft(4, '0');
    final month = ts.month.toString().padLeft(2, '0');
    final epochSec = ts.millisecondsSinceEpoch ~/ 1000;
    final cleanExt = extension.replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
    final safeUser = userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    return 'speaking/$year/$month/${safeUser}_$epochSec.$cleanExt';
  }

  /// Builds a public CDN URL if `cdnBaseUrl` is configured, otherwise falls back
  /// to the direct Object Storage object URL.
  String buildPublicUrl(String storageKey) {
    final normalizedKey = _normalizeKey(storageKey);
    final cdn = config.cdnBaseUrl;
    if (cdn != null && cdn.isNotEmpty) {
      final base = cdn.endsWith('/') ? cdn.substring(0, cdn.length - 1) : cdn;
      return '$base/$normalizedKey';
    }
    return _buildObjectUri(normalizedKey).toString();
  }

  /// Generates a presigned `PUT` URL so mobile/web clients can upload audio
  /// directly to S3/R2/MinIO without proxying binary payloads through MongoDB or the API.
  PresignedMediaUrl generatePresignedPutUrl({
    required String storageKey,
    required String contentType,
    Duration expiresIn = const Duration(minutes: 15),
    DateTime? now,
  }) {
    return _signUrl(
      method: 'PUT',
      storageKey: storageKey,
      expiresIn: expiresIn,
      now: now,
      contentType: contentType,
    );
  }

  /// Generates a presigned `GET` URL for temporary authenticated media playback
  /// or semi-offline asset caching.
  PresignedMediaUrl generatePresignedGetUrl({
    required String storageKey,
    Duration expiresIn = const Duration(hours: 1),
    DateTime? now,
  }) {
    return _signUrl(
      method: 'GET',
      storageKey: storageKey,
      expiresIn: expiresIn,
      now: now,
    );
  }

  PresignedMediaUrl _signUrl({
    required String method,
    required String storageKey,
    required Duration expiresIn,
    DateTime? now,
    String? contentType,
  }) {
    if (config.accessKeyId.isEmpty || config.secretAccessKey.isEmpty) {
      throw StateError(
        'S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY must be configured to sign URLs.',
      );
    }

    final expiresSeconds = expiresIn.inSeconds;
    if (expiresSeconds < 1 || expiresSeconds > _maxPresignSeconds) {
      throw RangeError.range(
        expiresSeconds,
        1,
        _maxPresignSeconds,
        'expiresIn',
        'Presigned URL expiration must be between 1 second and 7 days.',
      );
    }

    final utcNow = (now ?? DateTime.now()).toUtc();
    final amzDate = _formatAmzDate(utcNow);
    final dateStamp = amzDate.substring(0, 8);
    final normalizedKey = _normalizeKey(storageKey);
    final objectUri = _buildObjectUri(normalizedKey);
    final hostHeader = _hostWithPort(objectUri);

    final credentialScope = '$dateStamp/${config.region}/s3/aws4_request';
    final signedHeadersMap = <String, String>{
      'host': hostHeader,
      if (contentType != null && contentType.isNotEmpty)
        'content-type': contentType,
    };

    final sortedHeaderKeys = signedHeadersMap.keys.toList()..sort();
    final signedHeaders = sortedHeaderKeys.join(';');
    final canonicalHeaders = sortedHeaderKeys
        .map((k) => '$k:${signedHeadersMap[k]!.trim()}\n')
        .join();

    final queryParams = <String, String>{
      'X-Amz-Algorithm': 'AWS4-HMAC-SHA256',
      'X-Amz-Credential': '${config.accessKeyId}/$credentialScope',
      'X-Amz-Date': amzDate,
      'X-Amz-Expires': '$expiresSeconds',
      'X-Amz-SignedHeaders': signedHeaders,
    };

    final sortedQueryKeys = queryParams.keys.toList()..sort();
    final canonicalQueryString = sortedQueryKeys
        .map((k) => '${_awsEncode(k)}=${_awsEncode(queryParams[k]!)}')
        .join('&');

    final canonicalUri = _encodePath(objectUri.path);
    final canonicalRequest = <String>[
      method.toUpperCase(),
      canonicalUri,
      canonicalQueryString,
      canonicalHeaders,
      signedHeaders,
      'UNSIGNED-PAYLOAD',
    ].join('\n');

    final canonicalRequestHash =
        sha256.convert(utf8.encode(canonicalRequest)).toString();
    final stringToSign = <String>[
      'AWS4-HMAC-SHA256',
      amzDate,
      credentialScope,
      canonicalRequestHash,
    ].join('\n');

    final signingKey = _deriveSigningKey(
      config.secretAccessKey,
      dateStamp,
      config.region,
      's3',
    );
    final signature = Hmac(sha256, signingKey)
        .convert(utf8.encode(stringToSign))
        .toString();

    final signedUrl =
        '${objectUri.scheme}://$hostHeader$canonicalUri?$canonicalQueryString&X-Amz-Signature=$signature';

    return PresignedMediaUrl(
      url: signedUrl,
      storageKey: normalizedKey,
      method: method.toUpperCase(),
      expiresAt: utcNow.add(Duration(seconds: expiresSeconds)),
      headers: <String, String>{
        if (contentType != null && contentType.isNotEmpty)
          'Content-Type': contentType,
      },
    );
  }

  Uri _buildObjectUri(String normalizedKey) {
    final base = Uri.parse(config.endpoint);
    final baseSegments =
        base.pathSegments.where((segment) => segment.isNotEmpty).toList();
    final keySegments =
        normalizedKey.split('/').where((segment) => segment.isNotEmpty).toList();

    if (config.usePathStyle) {
      return base.replace(
        pathSegments: <String>[...baseSegments, config.bucket, ...keySegments],
      );
    }

    return base.replace(
      host: '${config.bucket}.${base.host}',
      pathSegments: <String>[...baseSegments, ...keySegments],
    );
  }

  String _normalizeKey(String storageKey) {
    final trimmed = storageKey.trim();
    return trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
  }

  String _hostWithPort(Uri uri) {
    final isDefaultPort = (uri.scheme == 'https' && uri.port == 443) ||
        (uri.scheme == 'http' && uri.port == 80) ||
        !uri.hasPort;
    return isDefaultPort ? uri.host : '${uri.host}:${uri.port}';
  }

  String _encodePath(String path) {
    if (path.isEmpty) return '/';
    return path.split('/').map(_awsEncode).join('/');
  }

  String _awsEncode(String value) {
    return Uri.encodeComponent(value)
        .replaceAll('+', '%20')
        .replaceAll('*', '%2A')
        .replaceAll('%7E', '~');
  }

  String _formatAmzDate(DateTime utc) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}'
        '${two(utc.month)}'
        '${two(utc.day)}'
        'T'
        '${two(utc.hour)}'
        '${two(utc.minute)}'
        '${two(utc.second)}'
        'Z';
  }

  List<int> _deriveSigningKey(
    String secretKey,
    String dateStamp,
    String region,
    String service,
  ) {
    final kDate = _hmacSha256(utf8.encode('AWS4$secretKey'), dateStamp);
    final kRegion = _hmacSha256(kDate, region);
    final kService = _hmacSha256(kRegion, service);
    return _hmacSha256(kService, 'aws4_request');
  }

  List<int> _hmacSha256(List<int> key, String data) {
    return Hmac(sha256, key).convert(utf8.encode(data)).bytes;
  }
}
