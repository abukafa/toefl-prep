import 'dart:math';

import 'package:dio/dio.dart';

import '../models/toefl_models.dart';
import '../storage/offline_cache_service.dart';

/// Dio client dengan baseUrl configurable (`--dart-define=API_BASE_URL`)
/// serta fallback offline/local seed realistis agar aplikasi langsung fungsional.
class ApiClient {
  ApiClient({
    required OfflineCacheService cache,
    Dio? dio,
  }) : _cache = cache,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: const String.fromEnvironment(
                 'API_BASE_URL',
                 defaultValue: 'http://localhost:4000/api/v1',
               ),
               connectTimeout: const Duration(seconds: 3),
               receiveTimeout: const Duration(seconds: 4),
               headers: const {'Content-Type': 'application/json'},
             ),
           );

  final Dio _dio;
  final OfflineCacheService _cache;

  Future<UserProfile> fetchProfile() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/me');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return UserProfile.fromJson(data);
      }
    } catch (_) {
      // Fallback ke seed lokal saat API belum aktif.
    }

    return UserProfile(
      id: '6650a1b2c3d4e5f600000001',
      name: 'Emma',
      email: 'emma@poltekkestasikmalaya.ac.id',
      role: 'student',
      cohortName: 'Class TOEFL-A (MVP Pilot)',
      institution: 'UPT Bahasa Poltekkes Tasikmalaya',
      targetBand: 5.5,
      currentBand: _cache.getCurrentBand(fallback: 4.2),
      todayMinutes: _cache.getTodayMinutes(fallback: 18),
      totalHours: 14.5,
      streakDays: _cache.getStreakDays(fallback: 7),
      aiCreditsUsed: _cache.getAiCreditsUsed(fallback: 7),
      aiCreditsLimit: 25,
      voiceRetentionConsent: _cache.getVoiceRetentionConsent(fallback: true),
      campusAnalyticsConsent: _cache.getCampusAnalyticsConsent(fallback: true),
    );
  }

  Future<List<DrillPack>> fetchDrills({String? section}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/drills',
        queryParameters: {
          if (section != null && section != 'all') 'section': section,
        },
      );
      final data = response.data?['data'] as List<dynamic>?;
      if (data != null) {
        return data
            .map((e) => DrillPack.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Fallback ke seed lokal.
    }

    final all = _seedDrills;
    if (section == null || section == 'all') return all;
    return all.where((d) => d.section == section).toList();
  }

  Future<DrillPack> fetchDrillDetail(String id) async {
    final cached = _cache.getCachedDrillPack(id);
    try {
      final response = await _dio.get<Map<String, dynamic>>('/drills/$id');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return DrillPack.fromJson(data);
      }
    } catch (_) {
      if (cached != null && cached.questions.isNotEmpty) {
        return cached;
      }
    }

    return _seedDrills.firstWhere(
      (d) => d.id == id,
      orElse: () => _seedDrills.first,
    );
  }

  Future<AttemptResult> submitAttempt({
    required String drillId,
    required String questionId,
    required String userResponse,
    required int durationSec,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/attempts',
        data: {
          'drillId': drillId,
          'questionId': questionId,
          'userResponse': userResponse,
          'durationSec': durationSec,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return AttemptResult.fromJson(data);
      }
    } catch (_) {
      // Evaluasi lokal dari seed soal.
    }

    final drill = _seedDrills.firstWhere(
      (d) => d.id == drillId,
      orElse: () => _seedDrills.first,
    );
    final question = drill.questions.firstWhere(
      (q) => q.id == questionId,
      orElse: () => drill.questions.first,
    );
    final correct = question.correctAnswer ?? 'a';
    final isCorrect = userResponse == correct;
    final currentBand = _cache.getCurrentBand(fallback: 4.2);
    final nextBand = isCorrect
        ? (currentBand + 0.1).clamp(1.0, 6.0)
        : currentBand;
    await _cache.setCurrentBand(nextBand);

    return AttemptResult(
      attemptId: 'local_${DateTime.now().millisecondsSinceEpoch}',
      isCorrect: isCorrect,
      correctAnswer: correct,
      explanation:
          question.explanation ??
          'Review the academic context clue to confirm the best answer.',
      updatedCurrentBand: nextBand,
    );
  }

  Future<SpeakingDiagnostic> diagnoseSpeaking({
    required String questionId,
    required String drillId,
    required int durationSec,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/speak/diagnose',
        data: {
          'questionId': questionId,
          'drillId': drillId,
          'audioStorageKey':
              'speaking/2026/12/emma_${DateTime.now().millisecondsSinceEpoch}.m4a',
          'durationSec': durationSec,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return SpeakingDiagnostic.fromJson(data);
      }
    } catch (_) {
      // Fallback diagnostik lokal yang realistis.
    }

    final nextUsed = (_cache.getAiCreditsUsed(fallback: 7) + 1).clamp(0, 25);
    await _cache.setAiCreditsUsed(nextUsed);

    return SpeakingDiagnostic(
      attemptId: 'spk_${DateTime.now().millisecondsSinceEpoch}',
      transcript:
          'The professor explains how urban heat islands raise nighttime city temperatures compared to surrounding rural areas, mainly due to dark asphalt surfaces and reduced vegetation.',
      bandScore: 4.5,
      pronunciation: 85,
      coherenceBand: 5.5,
      lexicalResourceLabel: 'High',
      fillerCount: 2,
      feedback:
          'Clear topic framing and academic vocabulary. Reduce brief pauses before your second example.',
      creditsUsed: nextUsed,
      creditsLimit: 25,
    );
  }

  Future<LabHandoffSession> createLabHandoff({
    required String drillId,
    String mode = 'full_mock',
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/lab-sync/handoff',
        data: {
          'action': 'create',
          'drillId': drillId,
          'mode': mode,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return LabHandoffSession.fromJson(data);
      }
    } catch (_) {
      // Fallback lokal generator kode 6 karakter.
    }

    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random();
    final suffix = List.generate(3, (_) => chars[rand.nextInt(chars.length)]).join();
    return LabHandoffSession(
      code: 'TFL$suffix',
      status: 'active',
      drillId: drillId,
      mode: mode,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)).toIso8601String(),
    );
  }

  Future<CohortAnalytics> fetchCohortAnalytics() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/cohort/analytics');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data != null) {
        return CohortAnalytics.fromJson(data);
      }
    } catch (_) {
      // Fallback seed analitik kohort 7 hari.
    }

    return const CohortAnalytics(
      cohortId: '6650a1b2c3d4e5f600000010',
      cohortName: 'Class TOEFL-A (MVP Pilot)',
      activeStudents: 48,
      averageBand: 4.5,
      targetAchievedPercent: 31.2,
      pendingAiReviews: 5,
      readingBand: 4.9,
      listeningBand: 4.4,
      speakingBand: 4.2,
      writingBand: 4.5,
      bandTrend: [
        BandTrendPoint(dayLabel: 'Mon', date: '2026-12-22', averageBand: 3.9),
        BandTrendPoint(dayLabel: 'Tue', date: '2026-12-23', averageBand: 4.1),
        BandTrendPoint(dayLabel: 'Wed', date: '2026-12-24', averageBand: 4.2),
        BandTrendPoint(dayLabel: 'Thu', date: '2026-12-25', averageBand: 4.4),
        BandTrendPoint(dayLabel: 'Fri', date: '2026-12-26', averageBand: 4.5),
        BandTrendPoint(dayLabel: 'Sat', date: '2026-12-27', averageBand: 4.8),
        BandTrendPoint(dayLabel: 'Sun', date: '2026-12-28', averageBand: 5.2),
      ],
    );
  }

  static final List<DrillPack> _seedDrills = [
    DrillPack(
      id: 'adaptive_warmup',
      title: 'Adaptive TOEFL Warmup',
      type: 'adaptive_warmup',
      section: 'mixed',
      estimatedMinutes: 5,
      questionCount: 4,
      isOfflineReady: true,
      questions: const [
        QuestionItem(
          id: 'q_warmup_1',
          section: 'reading',
          subSkill: 'complete_the_words',
          difficultyBand: 4.5,
          prompt: 'Choose the word that best completes the academic passage.',
          passage:
              'Photosynthesis is the biological pro____ by which green plants convert sunlight into chemical energy.',
          options: [
            QuestionOption(id: 'a', label: 'process'),
            QuestionOption(id: 'b', label: 'progress'),
            QuestionOption(id: 'c', label: 'project'),
            QuestionOption(id: 'd', label: 'promise'),
          ],
          correctAnswer: 'a',
          explanation:
              '"Process" accurately describes a series of natural biological actions.',
        ),
        QuestionItem(
          id: 'q_warmup_2',
          section: 'reading',
          subSkill: 'vocabulary_in_context',
          difficultyBand: 4.5,
          prompt: 'The word "mitigate" in the sentence is closest in meaning to:',
          passage:
              'Coastal wetlands help mitigate the impact of seasonal storm surges on nearby communities.',
          options: [
            QuestionOption(id: 'a', label: 'accelerate'),
            QuestionOption(id: 'b', label: 'reduce'),
            QuestionOption(id: 'c', label: 'measure'),
            QuestionOption(id: 'd', label: 'predict'),
          ],
          correctAnswer: 'b',
          explanation:
              '"Mitigate" means to make something less severe or harmful, i.e., reduce.',
        ),
        QuestionItem(
          id: 'q_warmup_3',
          section: 'listening',
          subSkill: 'lecture_main_idea',
          difficultyBand: 4.5,
          prompt: 'What is the main topic of the campus sustainability briefing?',
          passage:
              'Transcript snippet: "Today we are reviewing how rainwater harvesting lowers peak demand on municipal water systems."',
          options: [
            QuestionOption(id: 'a', label: 'Reducing municipal water demand'),
            QuestionOption(id: 'b', label: 'Building new dormitories'),
            QuestionOption(id: 'c', label: 'Replacing laboratory equipment'),
            QuestionOption(id: 'd', label: 'Scheduling final examinations'),
          ],
          correctAnswer: 'a',
          explanation:
              'The speaker directly focuses on rainwater harvesting lowering peak water demand.',
        ),
        QuestionItem(
          id: 'q_warmup_4',
          section: 'writing',
          subSkill: 'academic_tone',
          difficultyBand: 5.0,
          prompt: 'Which closing sentence is most appropriate for an email to your advisor?',
          options: [
            QuestionOption(id: 'a', label: 'Thanks a bunch, see ya tomorrow!'),
            QuestionOption(id: 'b', label: 'Thank you for your time and consideration.'),
            QuestionOption(id: 'c', label: 'Let me know asap.'),
            QuestionOption(id: 'd', label: 'Hope this works for u.'),
          ],
          correctAnswer: 'b',
          explanation:
              'Formal academic emails require polite, complete phrasing without slang.',
        ),
      ],
    ),
    DrillPack(
      id: 'complete_words',
      title: 'Complete the Words',
      type: 'micro_drill',
      section: 'reading',
      estimatedMinutes: 4,
      questionCount: 3,
      isOfflineReady: true,
      questions: const [
        QuestionItem(
          id: 'q_cw_1',
          section: 'reading',
          subSkill: 'complete_the_words',
          difficultyBand: 4.5,
          prompt: 'Select the accurate academic word for the blank.',
          passage:
              'Researchers observed a strong cor________ between sleep duration and memory retention.',
          options: [
            QuestionOption(id: 'a', label: 'correlation'),
            QuestionOption(id: 'b', label: 'correction'),
            QuestionOption(id: 'c', label: 'collection'),
            QuestionOption(id: 'd', label: 'collision'),
          ],
          correctAnswer: 'a',
          explanation:
              '"Correlation" expresses a mutual statistical relationship between two variables.',
        ),
        QuestionItem(
          id: 'q_cw_2',
          section: 'reading',
          subSkill: 'complete_the_words',
          difficultyBand: 4.5,
          prompt: 'Select the accurate academic word for the blank.',
          passage:
              'The archival manuscripts were carefully pre______ in climate-controlled vaults.',
          options: [
            QuestionOption(id: 'a', label: 'predicted'),
            QuestionOption(id: 'b', label: 'preserved'),
            QuestionOption(id: 'c', label: 'prevented'),
            QuestionOption(id: 'd', label: 'presented'),
          ],
          correctAnswer: 'b',
          explanation:
              '"Preserved" means kept safe from decay or damage.',
        ),
        QuestionItem(
          id: 'q_cw_3',
          section: 'reading',
          subSkill: 'complete_the_words',
          difficultyBand: 5.0,
          prompt: 'Select the accurate academic word for the blank.',
          passage:
              'Volcanic ash can temporarily dis____ regional air traffic patterns.',
          options: [
            QuestionOption(id: 'a', label: 'discuss'),
            QuestionOption(id: 'b', label: 'display'),
            QuestionOption(id: 'c', label: 'disrupt'),
            QuestionOption(id: 'd', label: 'dismiss'),
          ],
          correctAnswer: 'c',
          explanation:
              '"Disrupt" means to interrupt or cause disorder to normal operations.',
        ),
      ],
    ),
    DrillPack(
      id: 'academic_listening',
      title: 'Academic Listening',
      type: 'micro_drill',
      section: 'listening',
      estimatedMinutes: 6,
      questionCount: 3,
      isOfflineReady: true,
      questions: const [
        QuestionItem(
          id: 'q_al_1',
          section: 'listening',
          subSkill: 'detail_recall',
          difficultyBand: 4.5,
          prompt: 'Why does the professor mention coral bleaching?',
          passage:
              'Audio summary: Ocean warming causes corals to expel symbiotic algae, turning reefs white.',
          options: [
            QuestionOption(id: 'a', label: 'To illustrate thermal stress on marine ecosystems'),
            QuestionOption(id: 'b', label: 'To explain deep-sea mining techniques'),
            QuestionOption(id: 'c', label: 'To compare freshwater and saltwater fish'),
            QuestionOption(id: 'd', label: 'To describe tidal wave formation'),
          ],
          correctAnswer: 'a',
          explanation:
              'Coral bleaching is used as concrete evidence of rising ocean temperatures.',
        ),
        QuestionItem(
          id: 'q_al_2',
          section: 'listening',
          subSkill: 'speaker_attitude',
          difficultyBand: 5.0,
          prompt: 'What is the student’s main concern about the lab schedule?',
          passage:
              'Audio summary: The student asks if morning sessions can be swapped due to a clinical rotation.',
          options: [
            QuestionOption(id: 'a', label: 'A conflict with a clinical rotation'),
            QuestionOption(id: 'b', label: 'Lack of lab microscopes'),
            QuestionOption(id: 'c', label: 'Difficulty of the midterm exam'),
            QuestionOption(id: 'd', label: 'Missing textbook chapters'),
          ],
          correctAnswer: 'a',
          explanation:
              'The student specifically requests a swap because of a clinical rotation.',
        ),
        QuestionItem(
          id: 'q_al_3',
          section: 'listening',
          subSkill: 'inference',
          difficultyBand: 5.0,
          prompt: 'What will the librarian likely do next?',
          passage:
              'Audio summary: The librarian offers to place the reference journal on two-hour reserve.',
          options: [
            QuestionOption(id: 'a', label: 'Move the journal to short-term reserve'),
            QuestionOption(id: 'b', label: 'Order a replacement desk'),
            QuestionOption(id: 'c', label: 'Close the reading room early'),
            QuestionOption(id: 'd', label: 'Cancel the student’s library card'),
          ],
          correctAnswer: 'a',
          explanation:
              'Placing the item on two-hour reserve ensures all students can access it.',
        ),
      ],
    ),
    DrillPack(
      id: 'speaking_summary',
      title: 'Academic Lecture Summary',
      type: 'micro_drill',
      section: 'speaking',
      estimatedMinutes: 5,
      questionCount: 2,
      isOfflineReady: false,
      questions: const [
        QuestionItem(
          id: 'q_sp_1',
          section: 'speaking',
          subSkill: 'academic_lecture_summary',
          difficultyBand: 4.5,
          prompt:
              'Summarize how urban green roofs regulate building temperature and stormwater.',
          options: [
            QuestionOption(id: 'a', label: 'Start with main thesis, then 2 supporting effects'),
            QuestionOption(id: 'b', label: 'List unrelated city statistics'),
            QuestionOption(id: 'c', label: 'Repeat the prompt word for word'),
            QuestionOption(id: 'd', label: 'Skip the conclusion entirely'),
          ],
          correctAnswer: 'a',
          explanation:
              'High-scoring summaries state the central concept first and synthesize two examples.',
        ),
        QuestionItem(
          id: 'q_sp_2',
          section: 'speaking',
          subSkill: 'coherence_transitions',
          difficultyBand: 5.0,
          prompt: 'Which transition best introduces a contrasting finding in Speaking?',
          options: [
            QuestionOption(id: 'a', label: 'On the other hand, the field study showed...'),
            QuestionOption(id: 'b', label: 'And then like, yeah...'),
            QuestionOption(id: 'c', label: 'First of all, finally...'),
            QuestionOption(id: 'd', label: 'Because of that, maybe...'),
          ],
          correctAnswer: 'a',
          explanation:
              '"On the other hand" clearly signals contrast for coherence.',
        ),
      ],
    ),
    DrillPack(
      id: 'write_email',
      title: 'Write an Academic Email',
      type: 'micro_drill',
      section: 'writing',
      estimatedMinutes: 8,
      questionCount: 2,
      isOfflineReady: true,
      questions: const [
        QuestionItem(
          id: 'q_wr_1',
          section: 'writing',
          subSkill: 'write_an_email',
          difficultyBand: 4.5,
          prompt: 'Which subject line is clearest when requesting a lab extension?',
          options: [
            QuestionOption(id: 'a', label: 'Request for Lab Report Extension – BIO 204'),
            QuestionOption(id: 'b', label: 'Hello Professor'),
            QuestionOption(id: 'c', label: 'Urgent!! Read now'),
            QuestionOption(id: 'd', label: 'Question'),
          ],
          correctAnswer: 'a',
          explanation:
              'Including the specific request and course code helps faculty triage quickly.',
        ),
        QuestionItem(
          id: 'q_wr_2',
          section: 'writing',
          subSkill: 'write_an_email',
          difficultyBand: 5.0,
          prompt: 'What key detail should follow your reason for an extension?',
          options: [
            QuestionOption(id: 'a', label: 'A realistic proposed submission date'),
            QuestionOption(id: 'b', label: 'An unrelated weekend story'),
            QuestionOption(id: 'c', label: 'Demanding extra credit'),
            QuestionOption(id: 'd', label: 'Leaving the message unsigned'),
          ],
          correctAnswer: 'a',
          explanation:
              'Proposing a concrete submission date demonstrates responsibility.',
        ),
      ],
    ),
  ];
}
