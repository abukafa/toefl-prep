import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Standard JSON envelope helpers for TOEFL REST API responses.
abstract final class ApiResponse {
  static const Map<String, String> _jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  static Response ok(Object? data, {Map<String, dynamic>? meta}) {
    return _envelope(200, data: data, meta: meta);
  }

  static Response created(Object? data, {Map<String, dynamic>? meta}) {
    return _envelope(201, data: data, meta: meta);
  }

  static Response error(
    int statusCode, {
    required String code,
    required String message,
    Map<String, dynamic>? details,
  }) {
    return Response(
      statusCode,
      headers: _jsonHeaders,
      body: jsonEncode(<String, dynamic>{
        'data': null,
        'meta': null,
        'error': <String, dynamic>{
          'code': code,
          'message': message,
          if (details != null) 'details': details,
        },
      }),
    );
  }

  static Response _envelope(
    int statusCode, {
    required Object? data,
    Map<String, dynamic>? meta,
  }) {
    return Response(
      statusCode,
      headers: _jsonHeaders,
      body: jsonEncode(<String, dynamic>{
        'data': data,
        'meta': meta,
        'error': null,
      }),
    );
  }
}
