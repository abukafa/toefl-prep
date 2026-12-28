import 'dart:convert';

import 'package:api/app.dart';
import 'package:api/repositories/toefl_repository.dart';
import 'package:api/services/google_auth_service.dart';
import 'package:api/utils/token_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  late InMemoryToeflRepository repo;
  late TokenService tokenService;
  late Handler app;
  late Map<String, Map<String, dynamic>> mockGoogleProfiles;
  late bool adminBootstrapped;

  setUp(() async {
    repo = InMemoryToeflRepository();
    await repo.init();
    tokenService = TokenService(secret: 'test-secret-key');
    mockGoogleProfiles = <String, Map<String, dynamic>>{};
    adminBootstrapped = false;

    final mockHttp = MockClient((http.Request request) async {
      if (request.url.host == 'oauth2.googleapis.com' &&
          request.url.path == '/tokeninfo') {
        final token = request.url.queryParameters['id_token'] ?? '';
        final profile = mockGoogleProfiles['id:$token'];
        if (profile == null) {
          return http.Response(
            jsonEncode(<String, dynamic>{'error_description': 'Invalid Value'}),
            400,
          );
        }
        return http.Response(jsonEncode(profile), 200);
      }

      if (request.url.host == 'www.googleapis.com' &&
          request.url.path == '/oauth2/v3/userinfo') {
        final auth = request.headers['authorization'] ?? '';
        final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
        final profile = mockGoogleProfiles['access:$token'];
        if (profile == null) {
          return http.Response(
            jsonEncode(<String, dynamic>{'error': 'invalid_token'}),
            401,
          );
        }
        return http.Response(jsonEncode(profile), 200);
      }

      return http.Response('Not found', 404);
    });

    final googleAuthService = GoogleAuthService(
      config: const GoogleAuthConfig(clientId: 'test-google-client-id'),
      httpClient: mockHttp,
    );

    app = buildToeflApp(
      repository: repo,
      tokenService: tokenService,
      googleAuthService: googleAuthService,
    );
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

  Future<Map<String, dynamic>> googleSignIn({
    required String email,
    String name = 'Google User',
    String? picture = 'https://example.com/avatar.png',
    String? sub,
    bool useAccessToken = false,
  }) async {
    final tokenKey = 'tok-${email.toLowerCase()}';
    final profile = <String, dynamic>{
      'sub': sub ?? 'sub-${email.toLowerCase()}',
      'email': email,
      'name': name,
      if (picture != null) 'picture': picture,
      'aud': 'test-google-client-id',
      'email_verified': useAccessToken ? true : 'true',
    };
    if (useAccessToken) {
      mockGoogleProfiles['access:$tokenKey'] = profile;
    } else {
      mockGoogleProfiles['id:$tokenKey'] = profile;
    }

    final res = await sendJson(
      'POST',
      '/api/v1/auth/google',
      body: useAccessToken
          ? <String, dynamic>{'accessToken': tokenKey}
          : <String, dynamic>{'idToken': tokenKey},
    );
    return res;
  }

  Future<String> bootstrapAdmin() async {
    final res = await googleSignIn(
      email: 'admin@poltekkes-tsm.ac.id',
      name: 'Admin UPT Bahasa',
      picture: 'https://example.com/admin.png',
    );
    expect(res['statusCode'], 200);
    adminBootstrapped = true;
    final data = res['body']['data'] as Map<String, dynamic>;
    return data['accessToken'] as String;
  }

  Future<String> loginAsStudent([
    String email = 'emma.student@poltekkes-tsm.ac.id',
    String name = 'Emma',
  ]) async {
    if (!adminBootstrapped) {
      await bootstrapAdmin();
    }
    final res = await googleSignIn(
      email: email,
      name: name,
      picture: 'https://example.com/emma.png',
    );
    expect(res['statusCode'], 200);
    final data = res['body']['data'] as Map<String, dynamic>;
    return data['accessToken'] as String;
  }

  Future<String> loginAsLecturer([
    String email = 'hendra.lecturer@poltekkes-tsm.ac.id',
    String name = 'Dr. Hendra Wijaya',
  ]) async {
    final adminToken = await bootstrapAdmin();
    final inviteRes = await sendJson(
      'POST',
      '/api/v1/admin/users/invite',
      token: adminToken,
      body: <String, dynamic>{
        'email': email,
        'role': 'lecturer',
        'name': name,
      },
    );
    expect(inviteRes['statusCode'], 201);
    final res = await googleSignIn(email: email, name: name);
    expect(res['statusCode'], 200);
    final data = res['body']['data'] as Map<String, dynamic>;
    return data['accessToken'] as String;
  }

  group('Auth & Profile', () {
    test(
        'First Google user becomes admin with avatarUrl, second becomes student',
        () async {
      final firstRes = await googleSignIn(
        email: 'first.admin@poltekkes-tsm.ac.id',
        name: 'First Admin',
        picture: 'https://example.com/first-admin.png',
      );
      expect(firstRes['statusCode'], 200);
      final firstData = firstRes['body']['data'] as Map<String, dynamic>;
      expect(firstData['accessToken'], isNotEmpty);
      final firstUser = firstData['user'] as Map<String, dynamic>;
      expect(firstUser['role'], 'admin');
      expect(firstUser['avatarUrl'], 'https://example.com/first-admin.png');

      final secondRes = await googleSignIn(
        email: 'second.student@poltekkes-tsm.ac.id',
        name: 'Second Student',
        picture: 'https://example.com/second.png',
        useAccessToken: true,
      );
      expect(secondRes['statusCode'], 200);
      final secondData = secondRes['body']['data'] as Map<String, dynamic>;
      final secondUser = secondData['user'] as Map<String, dynamic>;
      expect(secondUser['role'], 'student');
      expect(secondUser['avatarUrl'], 'https://example.com/second.png');
    });

    test('POST /api/v1/auth/login returns 410 AUTH_DEPRECATED', () async {
      final res = await sendJson(
        'POST',
        '/api/v1/auth/login',
        body: <String, dynamic>{
          'email': 'emma.student@poltekkes-tsm.ac.id',
          'password': 'ToeflDemo2026!',
        },
      );
      expect(res['statusCode'], 410);
      expect(
        (res['body']['error'] as Map<String, dynamic>)['code'],
        'AUTH_DEPRECATED',
      );
    });

    test('GET /api/v1/me returns profile, avatarUrl, cohort, and aiCredits',
        () async {
      final token = await loginAsStudent();
      final res = await sendJson('GET', '/api/v1/me', token: token);
      expect(res['statusCode'], 200);
      final data = res['body']['data'] as Map<String, dynamic>;
      expect(data['email'], 'emma.student@poltekkes-tsm.ac.id');
      expect(data['avatarUrl'], 'https://example.com/emma.png');
      expect((data['aiCredits'] as Map<String, dynamic>)['limit'], greaterThan(0));
    });
  });

  group('Drills & Attempts', () {
    test('GET /api/v1/drills and /drills/:id hide correctAnswer', () async {
      final token = await loginAsStudent();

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
      final token = await loginAsStudent();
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
      final studentToken = await loginAsStudent();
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
      final adminToken = await bootstrapAdmin();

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

    test('Student is rejected with 403 on /api/v1/admin/drills', () async {
      final studentToken = await loginAsStudent();
      final res = await sendJson(
        'GET',
        '/api/v1/admin/drills',
        token: studentToken,
      );
      expect(res['statusCode'], 403);
      expect((res['body']['error'] as Map<String, dynamic>)['code'], 'FORBIDDEN');
    });

    test(
        'Admin can create, list, update, and archive a drill pack with questionIds',
        () async {
      final adminToken = await bootstrapAdmin();
      final studentToken = await loginAsStudent();

      // Create draft drill pack with questionIds
      final createRes = await sendJson(
        'POST',
        '/api/v1/admin/drills',
        token: adminToken,
        body: <String, dynamic>{
          'title': 'Reading Inference Pack',
          'type': 'micro_drill',
          'section': 'reading',
          'estimatedMinutes': 12,
          'questionIds': <String>[
            '6650a1b2c3d4e5f600000201',
            '6650a1b2c3d4e5f600000202',
          ],
          'isOfflineReady': true,
          'status': 'draft',
        },
      );
      expect(createRes['statusCode'], 201);
      final created = createRes['body']['data'] as Map<String, dynamic>;
      final drillId = created['id'] as String;
      expect(created['questionCount'], 2);
      expect(created['status'], 'draft');
      expect(
        created['questionIds'],
        <String>['6650a1b2c3d4e5f600000201', '6650a1b2c3d4e5f600000202'],
      );

      // Admin list includes draft drill with questionIds
      final adminListRes = await sendJson(
        'GET',
        '/api/v1/admin/drills?section=reading',
        token: adminToken,
      );
      expect(adminListRes['statusCode'], 200);
      final adminItems =
          (adminListRes['body']['data'] as List).cast<Map<String, dynamic>>();
      expect(adminItems.any((d) => d['id'] == drillId && d['status'] == 'draft'), isTrue);

      // Update drill pack to published with updated title and questionIds
      final patchRes = await sendJson(
        'PATCH',
        '/api/v1/admin/drills/$drillId',
        token: adminToken,
        body: <String, dynamic>{
          'title': 'Reading Inference Pack v2',
          'status': 'published',
          'questionIds': <String>['6650a1b2c3d4e5f600000201'],
        },
      );
      expect(patchRes['statusCode'], 200);
      final patched = patchRes['body']['data'] as Map<String, dynamic>;
      expect(patched['title'], 'Reading Inference Pack v2');
      expect(patched['status'], 'published');
      expect(patched['questionCount'], 1);
      expect(patched['questionIds'], <String>['6650a1b2c3d4e5f600000201']);

      // Public /api/v1/drills includes questionIds
      final studentListRes = await sendJson(
        'GET',
        '/api/v1/drills?section=reading',
        token: studentToken,
      );
      expect(studentListRes['statusCode'], 200);
      final studentItems =
          (studentListRes['body']['data'] as List).cast<Map<String, dynamic>>();
      final found = studentItems.firstWhere((d) => d['id'] == drillId);
      expect(found['questionIds'], <String>['6650a1b2c3d4e5f600000201']);
      expect(found['questionCount'], 1);

      // Soft-delete (archive)
      final deleteRes = await sendJson(
        'DELETE',
        '/api/v1/admin/drills/$drillId',
        token: adminToken,
      );
      expect(deleteRes['statusCode'], 200);
      final archived = deleteRes['body']['data'] as Map<String, dynamic>;
      expect(archived['id'], drillId);
      expect(archived['status'], 'archived');

      // Archived drill is excluded from both /api/v1/drills and /api/v1/admin/drills
      final afterDeleteStudent = await sendJson(
        'GET',
        '/api/v1/drills',
        token: studentToken,
      );
      final afterStudentItems = (afterDeleteStudent['body']['data'] as List)
          .cast<Map<String, dynamic>>();
      expect(afterStudentItems.any((d) => d['id'] == drillId), isFalse);

      final afterDeleteAdmin = await sendJson(
        'GET',
        '/api/v1/admin/drills',
        token: adminToken,
      );
      final afterAdminItems = (afterDeleteAdmin['body']['data'] as List)
          .cast<Map<String, dynamic>>();
      expect(afterAdminItems.any((d) => d['id'] == drillId), isFalse);
    });

    test('Lecturer can export cohort CSV', () async {
      await loginAsStudent();
      final lecturerToken = await loginAsLecturer();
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
      final studentToken = await loginAsStudent();

      // New user starts with used=0, limit=25 -> 25 remaining.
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
      expect(firstData['remainingCredits'], 24);

      // Consume remaining 24 credits.
      for (var i = 0; i < 24; i++) {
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
      final token = await loginAsStudent();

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
      final token = await loginAsStudent();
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
      final token = await loginAsStudent();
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
      final token = await loginAsStudent();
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

    test('GET /api/v1/cohorts/public and POST /api/v1/auth/register work',
        () async {
      final cohortsRes = await sendJson('GET', '/api/v1/cohorts/public');
      expect(cohortsRes['statusCode'], 200);
      final cohorts = cohortsRes['body']['data'] as List<dynamic>;
      expect(cohorts, isNotEmpty);
      final cohortId = (cohorts.first as Map<String, dynamic>)['id'] as String;

      // Reject non-poltekkes email domain
      final badDomainRes = await sendJson(
        'POST',
        '/api/v1/auth/register',
        body: <String, dynamic>{
          'name': 'Bukan Poltekkes',
          'email': 'user@gmail.com',
          'password': 'Password123!',
          'cohortId': cohortId,
        },
      );
      expect(badDomainRes['statusCode'], 400);

      // Register valid poltekkes student
      final regRes = await sendJson(
        'POST',
        '/api/v1/auth/register',
        body: <String, dynamic>{
          'name': 'Alya Putri',
          'email': 'alya.new@poltekkes-tsm.ac.id',
          'password': 'Password123!',
          'cohortId': cohortId,
          'targetBand': 5.5,
          'privacyConsent': <String, dynamic>{
            'voiceRetention': true,
            'campusAnalytics': true,
          },
        },
      );
      expect(regRes['statusCode'], 201);
      final regData = regRes['body']['data'] as Map<String, dynamic>;
      final token = regData['accessToken'] as String;
      expect(
        (regData['user'] as Map<String, dynamic>)['role'],
        'student',
      );

      // Duplicate email rejected with 409
      final dupRes = await sendJson(
        'POST',
        '/api/v1/auth/register',
        body: <String, dynamic>{
          'name': 'Alya Duplicate',
          'email': 'alya.new@poltekkes-tsm.ac.id',
          'password': 'Password123!',
          'cohortId': cohortId,
        },
      );
      expect(dupRes['statusCode'], 409);

      // Token works for GET /api/v1/me
      final meRes = await sendJson('GET', '/api/v1/me', token: token);
      expect(meRes['statusCode'], 200);
      expect(
        (meRes['body']['data'] as Map<String, dynamic>)['name'],
        'Alya Putri',
      );
    });

    test(
        'POST /api/v1/attempts evaluates write_an_email free-text and updates band',
        () async {
      final adminToken = await bootstrapAdmin();
      final studentToken = await loginAsStudent();

      final meBefore = await sendJson('GET', '/api/v1/me', token: studentToken);
      final bandBefore =
          ((meBefore['body']['data'] as Map<String, dynamic>)['currentBand']
                  as num)
              .toDouble();

      // Create a free-text write_an_email question
      final createQRes = await sendJson(
        'POST',
        '/api/v1/admin/questions',
        token: adminToken,
        body: <String, dynamic>{
          'section': 'writing',
          'subSkill': 'write_an_email',
          'difficultyBand': 4.5,
          'prompt':
              'Write an email to your clinical supervisor requesting a reschedule for tomorrow.',
          'options': <String>[],
          'explanation': 'Include greeting, clear reason, new date, and closing.',
          'status': 'published',
        },
      );
      expect(createQRes['statusCode'], 201);
      final questionId =
          (createQRes['body']['data'] as Map<String, dynamic>)['id'] as String;

      // Reject empty userResponse
      final emptyRes = await sendJson(
        'POST',
        '/api/v1/attempts',
        token: studentToken,
        body: <String, dynamic>{
          'questionId': questionId,
          'userResponse': '   ',
          'durationSec': 30,
        },
      );
      expect(emptyRes['statusCode'], 400);
      expect(
        (emptyRes['body']['error'] as Map<String, dynamic>)['code'],
        'VALIDATION_ERROR',
      );

      // Submit valid free-text email response
      final attemptRes = await sendJson(
        'POST',
        '/api/v1/attempts',
        token: studentToken,
        body: <String, dynamic>{
          'questionId': questionId,
          'userResponse':
              'Dear Dr. Sari,\n\nI am writing to respectfully request a reschedule for our clinical supervision session tomorrow because I have a mandatory campus vaccination duty. However, I am fully available on Thursday morning at 9:00 AM if that works for you.\n\nBest regards,\nEmma',
          'durationSec': 180,
        },
      );
      expect(attemptRes['statusCode'], 201);
      final data = attemptRes['body']['data'] as Map<String, dynamic>;
      expect(data['bandScore'], isA<num>());
      expect((data['bandScore'] as num).toDouble(), greaterThanOrEqualTo(3.5));
      expect((data['bandScore'] as num).toDouble(), lessThanOrEqualTo(6.0));
      expect(data['isCorrect'], isTrue);
      expect(data['modelUsed'], isNotEmpty);
      expect(data['explanation'], isNotEmpty);

      final updatedBand = (data['updatedCurrentBand'] as num).toDouble();
      expect(updatedBand, greaterThan(bandBefore));

      final meAfter = await sendJson('GET', '/api/v1/me', token: studentToken);
      expect(
        ((meAfter['body']['data'] as Map<String, dynamic>)['currentBand']
                as num)
            .toDouble(),
        updatedBand,
      );
    });

    test('Admin Master Data CRUD (users, cohorts, drills, band-config) + RBAC',
        () async {
      final adminRes = await googleSignIn(
        email: 'admin@poltekkes-tsm.ac.id',
        name: 'Admin UPT Bahasa',
      );
      expect(adminRes['statusCode'], 200);
      adminBootstrapped = true;
      final adminData = adminRes['body']['data'] as Map<String, dynamic>;
      final adminToken = adminData['accessToken'] as String;
      final adminId = (adminData['user'] as Map<String, dynamic>)['id'] as String;

      final studentToken = await loginAsStudent();
      final forbiddenUsers = await sendJson(
        'GET',
        '/api/v1/admin/users',
        token: studentToken,
      );
      expect(forbiddenUsers['statusCode'], 403);

      final forbiddenInvite = await sendJson(
        'POST',
        '/api/v1/admin/users/invite',
        token: studentToken,
        body: <String, dynamic>{
          'email': 'nope@poltekkes-tsm.ac.id',
          'role': 'lecturer',
        },
      );
      expect(forbiddenInvite['statusCode'], 403);

      final forbiddenRolePatch = await sendJson(
        'PATCH',
        '/api/v1/admin/users/$adminId/role',
        token: studentToken,
        body: <String, dynamic>{'role': 'student'},
      );
      expect(forbiddenRolePatch['statusCode'], 403);

      // Invite lecturer via /api/v1/admin/users/invite and verify Google sign-in inherits role
      final inviteRes = await sendJson(
        'POST',
        '/api/v1/admin/users/invite',
        token: adminToken,
        body: <String, dynamic>{
          'email': 'invited.lecturer@poltekkes-tsm.ac.id',
          'role': 'lecturer',
          'name': 'Invited Lecturer',
        },
      );
      expect(inviteRes['statusCode'], 201);
      final invitedData = inviteRes['body']['data'] as Map<String, dynamic>;
      expect(invitedData['authStatus'], 'invited');
      expect(invitedData['role'], 'lecturer');
      final invitedId = invitedData['id'] as String;

      final invitedLogin = await googleSignIn(
        email: 'invited.lecturer@poltekkes-tsm.ac.id',
        name: 'Invited Lecturer',
        picture: 'https://example.com/lecturer.png',
      );
      expect(invitedLogin['statusCode'], 200);
      final invitedUser =
          invitedLogin['body']['data']['user'] as Map<String, dynamic>;
      expect(invitedUser['role'], 'lecturer');
      expect(invitedUser['avatarUrl'], 'https://example.com/lecturer.png');

      // Update user role via PATCH /api/v1/admin/users/:id/role
      final rolePatchRes = await sendJson(
        'PATCH',
        '/api/v1/admin/users/$invitedId/role',
        token: adminToken,
        body: <String, dynamic>{'role': 'admin'},
      );
      expect(rolePatchRes['statusCode'], 200);
      expect(
        (rolePatchRes['body']['data'] as Map<String, dynamic>)['role'],
        'admin',
      );

      final cohortRes = await sendJson(
        'POST',
        '/api/v1/admin/cohorts',
        token: adminToken,
        body: <String, dynamic>{
          'name': 'Class TOEFL-B',
          'institution': 'UPT Bahasa',
          'semester': '2026/2027-2',
          'seatLimit': 40,
          'defaultAiCreditLimit': 30,
        },
      );
      expect(cohortRes['statusCode'], 201);
      final cohortId =
          (cohortRes['body']['data'] as Map<String, dynamic>)['id'] as String;

      final userRes = await sendJson(
        'POST',
        '/api/v1/admin/users',
        token: adminToken,
        body: <String, dynamic>{
          'name': 'Dosen Baru',
          'email': 'dosen.baru@poltekkes-tsm.ac.id',
          'password': 'LecturerPass123!',
          'role': 'lecturer',
          'cohortId': cohortId,
          'aiCreditLimit': 50,
        },
      );
      expect(userRes['statusCode'], 201);
      final lecturerId =
          (userRes['body']['data'] as Map<String, dynamic>)['id'] as String;

      // Newly created lecturer can log in with Google
      final lecturerLogin = await googleSignIn(
        email: 'dosen.baru@poltekkes-tsm.ac.id',
        name: 'Dosen Baru',
      );
      expect(lecturerLogin['statusCode'], 200);
      final lecturerToken =
          lecturerLogin['body']['data']['accessToken'] as String;
      expect(lecturerToken, isNotEmpty);

      // Assign lecturerIds to cohort & archive cohort
      final patchCohortRes = await sendJson(
        'PATCH',
        '/api/v1/admin/cohorts/$cohortId',
        token: adminToken,
        body: <String, dynamic>{
          'lecturerIds': <String>[lecturerId],
        },
      );
      expect(patchCohortRes['statusCode'], 200);
      expect(
        (patchCohortRes['body']['data'] as Map<String, dynamic>)['lecturerIds'],
        contains(lecturerId),
      );

      final archiveCohortRes = await sendJson(
        'DELETE',
        '/api/v1/admin/cohorts/$cohortId',
        token: adminToken,
      );
      expect(archiveCohortRes['statusCode'], 200);
      expect(
        (archiveCohortRes['body']['data'] as Map<String, dynamic>)['status'],
        'archived',
      );

      // Delete created user & verify self-delete is blocked
      final delUserRes = await sendJson(
        'DELETE',
        '/api/v1/admin/users/$lecturerId',
        token: adminToken,
      );
      expect(delUserRes['statusCode'], 200);

      final selfDelRes = await sendJson(
        'DELETE',
        '/api/v1/admin/users/$adminId',
        token: adminToken,
      );
      expect(selfDelRes['statusCode'], 400);

      final drillRes = await sendJson(
        'POST',
        '/api/v1/admin/drills',
        token: adminToken,
        body: <String, dynamic>{
          'title': 'Pilot Diagnostic Drill',
          'type': 'micro_drill',
          'section': 'reading',
          'estimatedMinutes': 10,
          'questionIds': <String>['6650a1b2c3d4e5f600000201'],
        },
      );
      expect(drillRes['statusCode'], 201);

      final bandRes = await sendJson(
        'PATCH',
        '/api/v1/admin/band-config',
        token: adminToken,
        body: <String, dynamic>{'objectiveStep': 0.2, 'aiBlendWeight': 0.4},
      );
      expect(bandRes['statusCode'], 200);
      expect(
        (bandRes['body']['data'] as Map<String, dynamic>)['objectiveStep'],
        0.2,
      );
    });
  });
}
