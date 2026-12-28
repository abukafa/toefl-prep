import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toefl/core/models/toefl_models.dart';
import 'package:toefl/core/network/api_client.dart';
import 'package:toefl/core/providers/app_providers.dart';
import 'package:toefl/core/storage/offline_cache_service.dart';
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
}
