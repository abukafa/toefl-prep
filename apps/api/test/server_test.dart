import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';
import 'package:test/test.dart';

void main() {
  const port = '18080';
  const host = 'http://127.0.0.1:$port';
  late Process p;

  setUp(() async {
    p = await Process.start(
      'dart',
      ['run', 'bin/server.dart'],
      environment: {'PORT': port},
    );
    await p.stdout.first;
  });

  tearDown(() => p.kill());

  test('Healthcheck root returns JSON envelope', () async {
    final response = await get(Uri.parse('$host/'));
    expect(response.statusCode, 200);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    expect(body['error'], isNull);
    expect((body['data'] as Map<String, dynamic>)['status'], 'ok');
  });

  test('Unknown route returns 404 JSON envelope', () async {
    final response = await get(Uri.parse('$host/foobar'));
    expect(response.statusCode, 404);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    expect((body['error'] as Map<String, dynamic>)['code'], 'NOT_FOUND');
  });
}
