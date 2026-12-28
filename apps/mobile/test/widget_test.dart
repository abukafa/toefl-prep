import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toefl/core/models/toefl_models.dart';
import 'package:toefl/core/network/api_client.dart';
import 'package:toefl/core/providers/app_providers.dart';
import 'package:toefl/core/storage/offline_cache_service.dart';
import 'package:toefl/features/drills/drill_runner_screen.dart';
import 'package:toefl/main.dart';

class _TestApiClient extends ApiClient {
  _TestApiClient(OfflineCacheService cache) : super(cache: cache);

  @override
  Future<UserProfile> fetchProfile() async {
    return const UserProfile(
      id: '6650a1b2c3d4e5f600000001',
      name: 'Emma',
      email: 'emma.student@poltekkes-tsm.ac.id',
      role: 'student',
      cohortName: 'Class TOEFL-A (MVP Pilot)',
      institution: 'UPT Bahasa Poltekkes Tasikmalaya',
      targetBand: 5.5,
      currentBand: 4.2,
      todayMinutes: 18,
      totalHours: 14.5,
      streakDays: 7,
      aiCreditsUsed: 7,
      aiCreditsLimit: 25,
      voiceRetentionConsent: true,
      campusAnalyticsConsent: true,
    );
  }

  @override
  Future<List<DrillPack>> fetchDrills({String? section}) async {
    return const [
      DrillPack(
        id: '6650a1b2c3d4e5f600000101',
        title: 'Adaptive TOEFL Warmup',
        type: 'adaptive_warmup',
        section: 'mixed',
        estimatedMinutes: 5,
        questionCount: 8,
        isOfflineReady: true,
        questions: [],
      ),
    ];
  }

  @override
  Future<CohortAnalytics> fetchCohortAnalytics() async {
    return const CohortAnalytics(
      cohortId: '6650a1b2c3d4e5f600000010',
      cohortName: 'Class TOEFL-A (MVP Pilot)',
      activeStudents: 7,
      averageBand: 4.5,
      targetAchievedPercent: 35.0,
      pendingAiReviews: 2,
      readingBand: 4.6,
      listeningBand: 4.3,
      speakingBand: 4.1,
      writingBand: 4.4,
      bandTrend: [],
    );
  }

  @override
  Future<List<PublicCohortOption>> fetchPublicCohorts() async {
    return const [
      PublicCohortOption(
        id: '6650a1b2c3d4e5f600000010',
        name: 'Class TOEFL-A (MVP Pilot)',
        institution: 'UPT Bahasa Poltekkes Tasikmalaya',
        semester: '2026/2027-1',
        seatLimit: 50,
        enrolledCount: 7,
        availableSeats: 43,
      ),
    ];
  }

  @override
  Future<({List<AdminQuestionItem> items, int page, int total, int totalPages})>
      fetchAdminQuestions({
    String? section,
    String? status,
    String? search,
    int page = 1,
    int limit = 10,
  }) async {
    return (
      items: const <AdminQuestionItem>[
        AdminQuestionItem(
          id: 'q1',
          section: 'reading',
          subSkill: 'complete_the_words',
          difficultyBand: 4.5,
          prompt: 'Sample question prompt for pagination test',
          options: [],
          explanation: 'Sample explanation',
          status: 'published',
          version: 1,
        ),
      ],
      page: page,
      total: 20,
      totalPages: 2,
    );
  }

  @override
  Future<DrillPack> fetchDrillDetail(String drillId) async {
    return const DrillPack(
      id: 'writing-drill-1',
      title: 'Write an Email',
      type: 'micro_drill',
      section: 'writing',
      estimatedMinutes: 7,
      questionCount: 1,
      isOfflineReady: true,
      questions: [
        QuestionItem(
          id: 'wq1',
          section: 'writing',
          subSkill: 'write_an_email',
          difficultyBand: 4.5,
          prompt: 'Write an email to your professor requesting an extension.',
          options: [],
          rubricHint: 'Include greeting and clear reason',
        ),
      ],
    );
  }

  @override
  Future<AttemptResult> submitAttempt({
    required String drillId,
    required String questionId,
    required String userResponse,
    required int durationSec,
  }) async {
    return const AttemptResult(
      attemptId: 'att-w1',
      isCorrect: true,
      correctAnswer: '',
      explanation: 'Clear structure and polite academic tone.',
      updatedCurrentBand: 4.8,
      bandScore: 5.0,
      modelUsed: 'gpt-4o-mini',
    );
  }
}

void main() {
  testWidgets('ToeflApp shows LoginScreen when unauthenticated', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const ToeflApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Sign In'), findsNWidgets(2));
    expect(find.text('Offline Demo'), findsNothing);
  });

  testWidgets('ToeflApp loads HomeScreen when auth token is cached', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'toefl_auth_access_token': 'cached-jwt-token',
    });
    final prefs = await SharedPreferences.getInstance();
    final cache = OfflineCacheService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(_TestApiClient(cache)),
        ],
        child: const ToeflApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Emma'), findsOneWidget);
    expect(find.text('Adaptive TOEFL Warmup'), findsOneWidget);
  });

  testWidgets('ToeflApp routes admin/lecturer role to AdminDashboardScreen', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'toefl_auth_access_token': 'cached-admin-jwt',
      'toefl_auth_role': 'admin',
    });
    final prefs = await SharedPreferences.getInstance();
    final cache = OfflineCacheService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(_TestApiClient(cache)),
        ],
        child: const ToeflApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cohort Overview'), findsOneWidget);
    expect(find.text('Class TOEFL-A (MVP Pilot)'), findsOneWidget);

    await tester.tap(find.text('Questions'));
    await tester.pumpAndSettle();

    expect(find.text('Page 1 of 2 (20)'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2 (20)'), findsOneWidget);
  });

  test('AttemptResult.fromJson parses bandScore and modelUsed', () {
    final result = AttemptResult.fromJson({
      'attemptId': 'att-123',
      'isCorrect': true,
      'correctAnswer': '',
      'explanation': 'Well-organized email.',
      'updatedCurrentBand': 4.6,
      'bandScore': 5.5,
      'modelUsed': 'gpt-4o-mini',
    });

    expect(result.attemptId, 'att-123');
    expect(result.bandScore, 5.5);
    expect(result.modelUsed, 'gpt-4o-mini');
  });

  testWidgets('DrillRunnerScreen supports free-text writing mode', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = OfflineCacheService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(_TestApiClient(cache)),
        ],
        child: const MaterialApp(
          home: DrillRunnerScreen(drillId: 'writing-drill-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Include greeting and clear reason'), findsOneWidget);
    expect(find.text('0 words'), findsOneWidget);
    expect(find.text('Submit Response'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'Dear Professor, may I request an extension?',
    );
    await tester.pump();

    expect(find.text('7 words'), findsOneWidget);

    await tester.tap(find.text('Submit Response'));
    await tester.pumpAndSettle();

    expect(find.text('Estimated Band 5.0 / 6.0'), findsOneWidget);
    expect(
      find.text('Clear structure and polite academic tone.'),
      findsOneWidget,
    );
  });

  testWidgets('ToeflApp navigates to RegisterScreen and validates poltekkes email', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = OfflineCacheService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(_TestApiClient(cache)),
        ],
        child: const ToeflApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsNWidgets(2));
    expect(find.textContaining('Class TOEFL-A'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full Name'),
      'Alya Putri',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Poltekkes Email'),
      'alya@gmail.com',
    );
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Email domain must contain "poltekkes"'),
      findsOneWidget,
    );
  });
}
