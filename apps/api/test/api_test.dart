import 'dart:convert';

import 'package:api/app.dart';
import 'package:api/repositories/toefl_repository.dart';
import 'package:api/utils/token_service.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  late InMemoryToeflRepository repo;
  late TokenService tokenService;
  late Handler app;

  setUp(() async {
    repo = InMemoryToeflRepository();
    await repo.init();
    tokenService = TokenService(secret: 'test-secret-key');
    app = buildToeflApp(repository: repo, tokenService: tokenService);
  });

  Future<Map<String, dynamic>> sendJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = <String, String>{
      'content-type': 'application/json',
      if (token != null) 'authorization': 'Bearer $token',
    };
    final req = Request(
      method,
      Uri.parse('http://localhost$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
    final res = await app(req);
    final parsed = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    return <String, dynamic>{
      'statusCode': res.statusCode,
      'headers': res.headers,
      'body': parsed,
    };
  }

  Future<String> loginAs(String email, String password) async {
    final res = await sendJson(
      'POST',
      '/api/v1/auth/login',
      body: <String, dynamic>{'email': email, 'password': password},
    );
    expect(res['statusCode'], 200);
    final data = res['body']['data'] as Map<String, dynamic>;
    return data['accessToken'] as String;
  }

  group('Auth & Profile', () {
    test('POST /api/v1/auth/login succeeds for valid seed student', () async {
      final res = await sendJson(
        'POST',
        '/api/v1/auth/login',
        body: <String, dynamic>{
          'email': 'emma.student@poltekkes-tsm.ac.id',
          'password': 'ToeflDemo2026!',
        },
      );
      expect(res['statusCode'], 200);
      final body = res['body'] as Map<String, dynamic>;
      expect(body['error'], isNull);
      final data = body['data'] as Map<String, dynamic>;
      expect(data['accessToken'], isNotEmpty);
      expect((data['user'] as Map<String, dynamic>)['role'], 'student');
    });

    test('POST /api/v1/auth/login rejects invalid password with 401', () async {
      final res = await sendJson(
        'POST',
        '/api/v1/auth/login',
        body: <String, dynamic>{
          'email': 'emma.student@poltekkes-tsm.ac.id',
          'password': 'wrong-password',
        },
      );
      expect(res['statusCode'], 401);
      expect((res['body']['error'] as Map<String, dynamic>)['code'], 'UNAUTHORIZED');
    });

    test('GET /api/v1/me returns profile, cohort, and aiCredits', () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final res = await sendJson('GET', '/api/v1/me', token: token);
      expect(res['statusCode'], 200);
      final data = res['body']['data'] as Map<String, dynamic>;
      expect(data['email'], 'emma.student@poltekkes-tsm.ac.id');
      expect((data['aiCredits'] as Map<String, dynamic>)['limit'], greaterThan(0));
    });
  });

  group('Drills & Attempts', () {
    test('GET /api/v1/drills and /drills/:id hide correctAnswer', () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');

      final listRes = await sendJson('GET', '/api/v1/drills', token: token);
      expect(listRes['statusCode'], 200);
      final drills = listRes['body']['data'] as List<dynamic>;
      expect(drills, isNotEmpty);

      final firstId = (drills.first as Map<String, dynamic>)['id'] as String;
      final detailRes =
          await sendJson('GET', '/api/v1/drills/$firstId', token: token);
      expect(detailRes['statusCode'], 200);
      final questions =
          (detailRes['body']['data'] as Map<String, dynamic>)['questions']
              as List<dynamic>;
      expect(questions, isNotEmpty);
      final firstQ = questions.first as Map<String, dynamic>;
      expect(firstQ.containsKey('correctAnswer'), isFalse);
      expect(firstQ.containsKey('explanation'), isFalse);
    });

    test('POST /api/v1/attempts grades objective question', () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final res = await sendJson(
        'POST',
        '/api/v1/attempts',
        token: token,
        body: <String, dynamic>{
          'drillId': '6650a1b2c3d4e5f600000101',
          'questionId': '6650a1b2c3d4e5f600000201',
          'userResponse': 'a',
          'durationSec': 20,
        },
      );
      expect(res['statusCode'], 201);
      final data = res['body']['data'] as Map<String, dynamic>;
      expect(data['isCorrect'], isTrue);
      expect(data['correctAnswer'], 'a');
    });
  });

  group('RBAC & Admin Question Bank', () {
    test('Student is rejected with 403 on /api/v1/admin/questions', () async {
      final studentToken =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final res = await sendJson(
        'GET',
        '/api/v1/admin/questions',
        token: studentToken,
      );
      expect(res['statusCode'], 403);
      expect((res['body']['error'] as Map<String, dynamic>)['code'], 'FORBIDDEN');
    });

    test('Admin can create, update, and soft-delete (archive) a question',
        () async {
      final adminToken =
          await loginAs('admin@poltekkes-tsm.ac.id', 'ToeflDemo2026!');

      // Create
      final createRes = await sendJson(
        'POST',
        '/api/v1/admin/questions',
        token: adminToken,
        body: <String, dynamic>{
          'section': 'writing',
          'subSkill': 'write_an_email',
          'difficultyBand': 4.5,
          'prompt': 'Write an email requesting an extension.',
          'explanation': 'Include reason and new proposed date.',
          'status': 'published',
        },
      );
      expect(createRes['statusCode'], 201);
      final created = createRes['body']['data'] as Map<String, dynamic>;
      final qId = created['id'] as String;
      expect(created['version'], 1);

      // Patch
      final patchRes = await sendJson(
        'PATCH',
        '/api/v1/admin/questions/$qId',
        token: adminToken,
        body: <String, dynamic>{'difficultyBand': 5.0},
      );
      expect(patchRes['statusCode'], 200);
      final patched = patchRes['body']['data'] as Map<String, dynamic>;
      expect(patched['difficultyBand'], 5.0);
      expect(patched['version'], 2);

      // Soft-delete
      final deleteRes = await sendJson(
        'DELETE',
        '/api/v1/admin/questions/$qId',
        token: adminToken,
      );
      expect(deleteRes['statusCode'], 200);
      final archived = deleteRes['body']['data'] as Map<String, dynamic>;
      expect(archived['id'], qId);
      expect(archived['status'], 'archived');

      // Verify persisted status is archived
      final persisted = await repo.findQuestionById(qId);
      expect(persisted?['status'], 'archived');
    });

    test('Lecturer can export cohort CSV', () async {
      final lecturerToken =
          await loginAs('hendra.lecturer@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final req = Request(
        'GET',
        Uri.parse(
          'http://localhost/api/v1/admin/export?cohortId=6650a1b2c3d4e5f600000010&format=csv',
        ),
        headers: <String, String>{
          'authorization': 'Bearer $lecturerToken',
        },
      );
      final res = await app(req);
      expect(res.statusCode, 200);
      expect(res.headers['content-type'], contains('text/csv'));
      final csv = await res.readAsString();
      expect(csv, contains('studentId,name,email,cohortName'));
      expect(csv, contains('emma.student@poltekkes-tsm.ac.id'));
    });
  });

  group('AiCreditGuardMiddleware & Speaking Diagnose', () {
    test('Deducts credit and returns 402 AI_QUOTA_EXCEEDED when exhausted',
        () async {
      final studentToken =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');

      // Emma starts with used=7, limit=25 in seed_mvp.json -> 18 remaining.
      final firstCall = await sendJson(
        'POST',
        '/api/v1/speak/diagnose',
        token: studentToken,
        body: <String, dynamic>{
          'questionId': '6650a1b2c3d4e5f600000215',
          'audioStorageKey': 'speaking/2026/12/emma_01.m4a',
          'durationSec': 50,
        },
      );
      expect(firstCall['statusCode'], 200);
      final firstData = firstCall['body']['data'] as Map<String, dynamic>;
      expect(firstData['bandScore'], inInclusiveRange(1.0, 6.0));
      expect(firstData['transcript'], isNotEmpty);
      expect(firstData['remainingCredits'], 17);

      // Consume remaining 17 credits.
      for (var i = 0; i < 17; i++) {
        final okCall = await sendJson(
          'POST',
          '/api/v1/speak/diagnose',
          token: studentToken,
          body: <String, dynamic>{
            'questionId': '6650a1b2c3d4e5f600000215',
            'audioStorageKey': 'speaking/2026/12/emma_loop_$i.m4a',
            'durationSec': 45,
          },
        );
        expect(okCall['statusCode'], 200);
      }

      // Next call must be blocked with 402 AI_QUOTA_EXCEEDED by AiCreditGuardMiddleware.
      final blockedCall = await sendJson(
        'POST',
        '/api/v1/speak/diagnose',
        token: studentToken,
        body: <String, dynamic>{
          'questionId': '6650a1b2c3d4e5f600000215',
          'audioStorageKey': 'speaking/2026/12/emma_over.m4a',
          'durationSec': 45,
        },
      );
      expect(blockedCall['statusCode'], 402);
      final err = blockedCall['body']['error'] as Map<String, dynamic>;
      expect(err['code'], 'AI_QUOTA_EXCEEDED');
      expect((err['details'] as Map<String, dynamic>)['used'], 25);
      expect((err['details'] as Map<String, dynamic>)['limit'], 25);
    });
  });

  group('Lab Sync & Cohort Analytics', () {
    test('POST /api/v1/lab-sync/handoff creates 6-digit code and claims it',
        () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');

      final createRes = await sendJson(
        'POST',
        '/api/v1/lab-sync/handoff',
        token: token,
        body: <String, dynamic>{
          'action': 'create',
          'drillId': '6650a1b2c3d4e5f600000101',
          'mode': 'full_mock',
        },
      );
      expect(createRes['statusCode'], 200);
      final created = createRes['body']['data'] as Map<String, dynamic>;
      final code = created['code'] as String;
      expect(RegExp(r'^\d{6}$').hasMatch(code), isTrue);
      expect(created['expiresAt'], isNotEmpty);

      final claimRes = await sendJson(
        'POST',
        '/api/v1/lab-sync/handoff',
        token: token,
        body: <String, dynamic>{'action': 'claim', 'code': code},
      );
      expect(claimRes['statusCode'], 200);
      expect((claimRes['body']['data'] as Map<String, dynamic>)['code'], code);
    });

    test('GET /api/v1/cohort/analytics returns cohort metrics', () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final res =
          await sendJson('GET', '/api/v1/cohort/analytics', token: token);
      expect(res['statusCode'], 200);
      final data = res['body']['data'] as Map<String, dynamic>;
      expect(data['cohortName'], 'Class TOEFL-A (MVP Pilot)');
      expect(
        (data['summary'] as Map<String, dynamic>)['activeStudents'],
        greaterThan(0),
      );
    });

    test('POST /api/v1/media/presign, PUT upload, and GET file work end-to-end',
        () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final presignRes = await sendJson(
        'POST',
        '/api/v1/media/presign',
        token: token,
        body: <String, dynamic>{
          'extension': 'wav',
          'contentType': 'audio/wav',
        },
      );
      expect(presignRes['statusCode'], 200);
      final data = presignRes['body']['data'] as Map<String, dynamic>;
      expect(data['mode'], 'local');
      final uploadUrl = data['uploadUrl'] as String;
      final cdnUrl = data['cdnUrl'] as String;

      final putReq = Request(
        'PUT',
        Uri.parse('http://localhost$uploadUrl'),
        headers: <String, String>{
          'authorization': 'Bearer $token',
          'content-type': 'audio/wav',
        },
        body: <int>[82, 73, 70, 70],
      );
      final putRes = await app(putReq);
      expect(putRes.statusCode, 200);

      final getReq = Request('GET', Uri.parse('http://localhost$cdnUrl'));
      final getRes = await app(getReq);
      expect(getRes.statusCode, 200);
      expect(getRes.headers['content-type'], 'audio/wav');
    });

    test('PATCH /api/v1/me/privacy updates user privacyConsent', () async {
      final token =
          await loginAs('emma.student@poltekkes-tsm.ac.id', 'ToeflDemo2026!');
      final patchRes = await sendJson(
        'PATCH',
        '/api/v1/me/privacy',
        token: token,
        body: <String, dynamic>{
          'voiceRetention': false,
          'campusAnalytics': true,
        },
      );
      expect(patchRes['statusCode'], 200);
      final data = patchRes['body']['data'] as Map<String, dynamic>;
      expect(data['voiceRetention'], isFalse);

      final meRes = await sendJson('GET', '/api/v1/me', token: token);
      expect(meRes['statusCode'], 200);
      final consent = (meRes['body']['data'] as Map<String, dynamic>)['privacyConsent']
          as Map<String, dynamic>;
      expect(consent['voiceRetention'], isFalse);
    });
  });
}
