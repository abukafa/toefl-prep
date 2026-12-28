/// DTO ringkas aplikasi TOEFL yang selaras dengan docs/api_contract.md.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    required this.cohortName,
    required this.institution,
    required this.targetBand,
    required this.currentBand,
    required this.todayMinutes,
    required this.totalHours,
    required this.streakDays,
    required this.aiCreditsUsed,
    required this.aiCreditsLimit,
    required this.voiceRetentionConsent,
    required this.campusAnalyticsConsent,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final String cohortName;
  final String institution;
  final double targetBand;
  final double currentBand;
  final int todayMinutes;
  final double totalHours;
  final int streakDays;
  final int aiCreditsUsed;
  final int aiCreditsLimit;
  final bool voiceRetentionConsent;
  final bool campusAnalyticsConsent;

  double get bandGap => (targetBand - currentBand).clamp(0.0, 6.0);
  int get aiCreditsRemaining => (aiCreditsLimit - aiCreditsUsed).clamp(0, aiCreditsLimit);

  UserProfile copyWith({
    String? avatarUrl,
    double? currentBand,
    int? todayMinutes,
    int? streakDays,
    int? aiCreditsUsed,
    bool? voiceRetentionConsent,
    bool? campusAnalyticsConsent,
  }) {
    return UserProfile(
      id: id,
      name: name,
      email: email,
      role: role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      cohortName: cohortName,
      institution: institution,
      targetBand: targetBand,
      currentBand: currentBand ?? this.currentBand,
      todayMinutes: todayMinutes ?? this.todayMinutes,
      totalHours: totalHours,
      streakDays: streakDays ?? this.streakDays,
      aiCreditsUsed: aiCreditsUsed ?? this.aiCreditsUsed,
      aiCreditsLimit: aiCreditsLimit,
      voiceRetentionConsent: voiceRetentionConsent ?? this.voiceRetentionConsent,
      campusAnalyticsConsent: campusAnalyticsConsent ?? this.campusAnalyticsConsent,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final cohort = json['cohort'] as Map<String, dynamic>? ?? const {};
    final summary = json['studySummary'] as Map<String, dynamic>? ?? const {};
    final credits = json['aiCredits'] as Map<String, dynamic>? ?? const {};
    final consent = json['privacyConsent'] as Map<String, dynamic>? ?? const {};

    return UserProfile(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'student',
      avatarUrl: json['avatarUrl'] as String?,
      cohortName: cohort['name'] as String? ?? '',
      institution: cohort['institution'] as String? ?? '',
      targetBand: (json['targetBand'] as num?)?.toDouble() ?? 0.0,
      currentBand: (json['currentBand'] as num?)?.toDouble() ?? 0.0,
      todayMinutes: (summary['todayMinutes'] as num?)?.toInt() ?? 0,
      totalHours: (summary['totalHours'] as num?)?.toDouble() ?? 0.0,
      streakDays: (summary['streakDays'] as num?)?.toInt() ?? 0,
      aiCreditsUsed: (credits['used'] as num?)?.toInt() ?? 0,
      aiCreditsLimit: (credits['limit'] as num?)?.toInt() ?? 0,
      voiceRetentionConsent: consent['voiceRetention'] as bool? ?? true,
      campusAnalyticsConsent: consent['campusAnalytics'] as bool? ?? true,
    );
  }
}

class QuestionOption {
  const QuestionOption({required this.id, required this.label});

  final String id;
  final String label;

  factory QuestionOption.fromJson(Map<String, dynamic> json) {
    return QuestionOption(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'label': label};
}

class MediaAsset {
  const MediaAsset({
    required this.id,
    required this.type,
    required this.cdnUrl,
    this.durationSec,
    this.mimeType,
  });

  final String id;
  final String type;
  final String cdnUrl;
  final int? durationSec;
  final String? mimeType;

  factory MediaAsset.fromJson(Map<String, dynamic> json) {
    return MediaAsset(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'audio',
      cdnUrl: json['cdnUrl'] as String? ?? '',
      durationSec: (json['durationSec'] as num?)?.toInt(),
      mimeType: json['mimeType'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'cdnUrl': cdnUrl,
    'durationSec': durationSec,
    'mimeType': mimeType,
  };
}

class QuestionItem {
  const QuestionItem({
    required this.id,
    required this.section,
    required this.subSkill,
    required this.difficultyBand,
    required this.prompt,
    this.passage,
    this.media,
    required this.options,
    this.correctAnswer,
    this.explanation,
    this.rubricHint,
  });

  final String id;
  final String section;
  final String subSkill;
  final double difficultyBand;
  final String prompt;
  final String? passage;
  final MediaAsset? media;
  final List<QuestionOption> options;
  final String? correctAnswer;
  final String? explanation;
  final String? rubricHint;

  factory QuestionItem.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'] as List<dynamic>? ?? const [];
    final rawMedia = json['media'] as Map<String, dynamic>?;
    return QuestionItem(
      id: json['id'] as String? ?? '',
      section: json['section'] as String? ?? 'reading',
      subSkill: json['subSkill'] as String? ?? '',
      difficultyBand: (json['difficultyBand'] as num?)?.toDouble() ?? 4.5,
      prompt: json['prompt'] as String? ?? '',
      passage: json['passage'] as String?,
      media: rawMedia != null ? MediaAsset.fromJson(rawMedia) : null,
      options: rawOptions
          .map((e) => QuestionOption.fromJson(e as Map<String, dynamic>))
          .toList(),
      correctAnswer: json['correctAnswer'] as String?,
      explanation: json['explanation'] as String?,
      rubricHint: json['rubricHint'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'section': section,
    'subSkill': subSkill,
    'difficultyBand': difficultyBand,
    'prompt': prompt,
    'passage': passage,
    'media': media?.toJson(),
    'options': options.map((e) => e.toJson()).toList(),
    'correctAnswer': correctAnswer,
    'explanation': explanation,
    'rubricHint': rubricHint,
  };
}

class DrillPack {
  const DrillPack({
    required this.id,
    required this.title,
    required this.type,
    required this.section,
    required this.estimatedMinutes,
    required this.questionCount,
    required this.isOfflineReady,
    this.questions = const [],
    this.questionIds = const [],
    this.status = 'published',
  });

  final String id;
  final String title;
  final String type;
  final String section;
  final int estimatedMinutes;
  final int questionCount;
  final bool isOfflineReady;
  final List<QuestionItem> questions;
  final List<String> questionIds;
  final String status;

  String get metaLabel => '$estimatedMinutes min • $questionCount Qs';

  DrillPack copyWith({
    List<QuestionItem>? questions,
    List<String>? questionIds,
    String? status,
  }) {
    return DrillPack(
      id: id,
      title: title,
      type: type,
      section: section,
      estimatedMinutes: estimatedMinutes,
      questionCount: questionCount,
      isOfflineReady: isOfflineReady,
      questions: questions ?? this.questions,
      questionIds: questionIds ?? this.questionIds,
      status: status ?? this.status,
    );
  }

  factory DrillPack.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'] as List<dynamic>? ?? const [];
    final parsedQuestions = rawQuestions
        .map((e) => QuestionItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final rawQuestionIds = json['questionIds'] as List<dynamic>? ?? const [];
    final parsedQuestionIds = rawQuestionIds.map((e) => e.toString()).toList();

    return DrillPack(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      type: json['type'] as String? ?? 'micro_drill',
      section: json['section'] as String? ?? 'reading',
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 5,
      questionCount: (json['questionCount'] as num?)?.toInt() ?? parsedQuestions.length,
      isOfflineReady: json['isOfflineReady'] as bool? ?? true,
      questions: parsedQuestions,
      questionIds: parsedQuestionIds,
      status: json['status'] as String? ?? 'published',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'type': type,
    'section': section,
    'estimatedMinutes': estimatedMinutes,
    'questionCount': questionCount,
    'isOfflineReady': isOfflineReady,
    'questions': questions.map((e) => e.toJson()).toList(),
    'questionIds': questionIds,
    'status': status,
  };
}

class AttemptResult {
  const AttemptResult({
    required this.attemptId,
    required this.isCorrect,
    required this.correctAnswer,
    required this.explanation,
    required this.updatedCurrentBand,
    this.bandScore,
    this.modelUsed,
  });

  final String attemptId;
  final bool isCorrect;
  final String correctAnswer;
  final String explanation;
  final double updatedCurrentBand;
  final double? bandScore;
  final String? modelUsed;

  factory AttemptResult.fromJson(Map<String, dynamic> json) {
    return AttemptResult(
      attemptId: json['attemptId'] as String? ?? '',
      isCorrect: json['isCorrect'] as bool? ?? false,
      correctAnswer: json['correctAnswer'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      updatedCurrentBand: (json['updatedCurrentBand'] as num?)?.toDouble() ?? 4.3,
      bandScore: (json['bandScore'] as num?)?.toDouble(),
      modelUsed: json['modelUsed'] as String?,
    );
  }
}

class SpeakingDiagnostic {
  const SpeakingDiagnostic({
    required this.attemptId,
    required this.transcript,
    required this.bandScore,
    required this.pronunciation,
    required this.coherenceBand,
    required this.lexicalResourceLabel,
    required this.fillerCount,
    required this.feedback,
    required this.creditsUsed,
    required this.creditsLimit,
  });

  final String attemptId;
  final String transcript;
  final double bandScore;
  final int pronunciation;
  final double coherenceBand;
  final String lexicalResourceLabel;
  final int fillerCount;
  final String feedback;
  final int creditsUsed;
  final int creditsLimit;

  int get creditsRemaining => (creditsLimit - creditsUsed).clamp(0, creditsLimit);

  factory SpeakingDiagnostic.fromJson(Map<String, dynamic> json) {
    final eval = json['aiEvaluation'] as Map<String, dynamic>? ?? const {};
    final credits = json['aiCredits'] as Map<String, dynamic>? ?? const {};
    final lexicalScore = (eval['lexicalResource'] as num?)?.toInt() ?? 78;

    return SpeakingDiagnostic(
      attemptId: json['attemptId'] as String? ?? '',
      transcript: json['transcript'] as String? ?? '',
      bandScore: (eval['bandScore'] as num?)?.toDouble() ?? 4.5,
      pronunciation: (eval['pronunciation'] as num?)?.toInt() ?? 85,
      coherenceBand: (eval['coherenceBand'] as num?)?.toDouble() ?? 5.5,
      lexicalResourceLabel: lexicalScore >= 75 ? 'High' : 'Moderate',
      fillerCount: (eval['fillerCount'] as num?)?.toInt() ?? 2,
      feedback: eval['feedback'] as String? ?? '',
      creditsUsed: (credits['used'] as num?)?.toInt() ?? 7,
      creditsLimit: (credits['limit'] as num?)?.toInt() ?? 25,
    );
  }
}

class LabHandoffSession {
  const LabHandoffSession({
    required this.code,
    required this.status,
    required this.drillId,
    required this.mode,
    required this.expiresAt,
  });

  final String code;
  final String status;
  final String drillId;
  final String mode;
  final String expiresAt;

  factory LabHandoffSession.fromJson(Map<String, dynamic> json) {
    return LabHandoffSession(
      code: json['code'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      drillId: json['drillId'] as String? ?? '',
      mode: json['mode'] as String? ?? 'full_mock',
      expiresAt: json['expiresAt'] as String? ?? '',
    );
  }
}

class BandTrendPoint {
  const BandTrendPoint({
    required this.dayLabel,
    required this.date,
    required this.averageBand,
  });

  final String dayLabel;
  final String date;
  final double averageBand;

  factory BandTrendPoint.fromJson(Map<String, dynamic> json, String dayLabel) {
    return BandTrendPoint(
      dayLabel: dayLabel,
      date: json['date'] as String? ?? '',
      averageBand: (json['averageBand'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CohortAnalytics {
  const CohortAnalytics({
    required this.cohortId,
    required this.cohortName,
    required this.activeStudents,
    required this.averageBand,
    required this.targetAchievedPercent,
    required this.pendingAiReviews,
    required this.readingBand,
    required this.listeningBand,
    required this.speakingBand,
    required this.writingBand,
    required this.bandTrend,
  });

  final String cohortId;
  final String cohortName;
  final int activeStudents;
  final double averageBand;
  final double targetAchievedPercent;
  final int pendingAiReviews;
  final double readingBand;
  final double listeningBand;
  final double speakingBand;
  final double writingBand;
  final List<BandTrendPoint> bandTrend;

  factory CohortAnalytics.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    final skills = json['skillBreakdown'] as Map<String, dynamic>? ?? const {};
    final rawTrend = json['bandTrend'] as List<dynamic>? ?? const [];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return CohortAnalytics(
      cohortId: json['cohortId'] as String? ?? '',
      cohortName: json['cohortName'] as String? ?? '',
      activeStudents: (summary['activeStudents'] as num?)?.toInt() ?? 0,
      averageBand: (summary['averageBand'] as num?)?.toDouble() ?? 0.0,
      targetAchievedPercent:
          (summary['targetAchievedPercent'] as num?)?.toDouble() ?? 0.0,
      pendingAiReviews: (summary['pendingAiReviews'] as num?)?.toInt() ?? 0,
      readingBand: (skills['reading'] as num?)?.toDouble() ?? 0.0,
      listeningBand: (skills['listening'] as num?)?.toDouble() ?? 0.0,
      speakingBand: (skills['speaking'] as num?)?.toDouble() ?? 0.0,
      writingBand: (skills['writing'] as num?)?.toDouble() ?? 0.0,
      bandTrend: List.generate(rawTrend.length, (i) {
        final label = i < days.length ? days[i] : 'D${i + 1}';
        return BandTrendPoint.fromJson(rawTrend[i] as Map<String, dynamic>, label);
      }),
    );
  }
}

class AdminQuestionItem {
  const AdminQuestionItem({
    required this.id,
    required this.section,
    required this.subSkill,
    required this.difficultyBand,
    required this.prompt,
    this.passage,
    required this.options,
    this.correctAnswer,
    required this.explanation,
    this.rubricHint,
    required this.status,
    required this.version,
  });

  final String id;
  final String section;
  final String subSkill;
  final double difficultyBand;
  final String prompt;
  final String? passage;
  final List<QuestionOption> options;
  final String? correctAnswer;
  final String explanation;
  final String? rubricHint;
  final String status;
  final int version;

  factory AdminQuestionItem.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'] as List<dynamic>? ?? const [];
    return AdminQuestionItem(
      id: json['id'] as String? ?? '',
      section: json['section'] as String? ?? 'reading',
      subSkill: json['subSkill'] as String? ?? '',
      difficultyBand: (json['difficultyBand'] as num?)?.toDouble() ?? 4.5,
      prompt: json['prompt'] as String? ?? '',
      passage: json['passage'] as String?,
      options: rawOptions
          .map((e) => QuestionOption.fromJson(e as Map<String, dynamic>))
          .toList(),
      correctAnswer: json['correctAnswer']?.toString(),
      explanation: json['explanation'] as String? ?? '',
      rubricHint: json['rubricHint'] as String?,
      status: json['status'] as String? ?? 'published',
      version: (json['version'] as num?)?.toInt() ?? 1,
    );
  }
}

class PublicCohortOption {
  const PublicCohortOption({
    required this.id,
    required this.name,
    required this.institution,
    required this.semester,
    required this.seatLimit,
    required this.enrolledCount,
    required this.availableSeats,
  });

  final String id;
  final String name;
  final String institution;
  final String semester;
  final int seatLimit;
  final int enrolledCount;
  final int availableSeats;

  factory PublicCohortOption.fromJson(Map<String, dynamic> json) {
    return PublicCohortOption(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      institution: json['institution'] as String? ?? '',
      semester: json['semester'] as String? ?? '',
      seatLimit: (json['seatLimit'] as num?)?.toInt() ?? 50,
      enrolledCount: (json['enrolledCount'] as num?)?.toInt() ?? 0,
      availableSeats: (json['availableSeats'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminUserItem {
  const AdminUserItem({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.authStatus = 'active',
    this.cohortId,
    required this.targetBand,
    required this.currentBand,
    required this.aiCreditsUsed,
    required this.aiCreditsLimit,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final String authStatus;
  final String? cohortId;
  final double targetBand;
  final double currentBand;
  final int aiCreditsUsed;
  final int aiCreditsLimit;

  factory AdminUserItem.fromJson(Map<String, dynamic> json) {
    return AdminUserItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'student',
      avatarUrl: json['avatarUrl'] as String?,
      authStatus: json['authStatus'] as String? ?? 'active',
      cohortId: json['cohortId'] as String?,
      targetBand: (json['targetBand'] as num?)?.toDouble() ?? 5.5,
      currentBand: (json['currentBand'] as num?)?.toDouble() ?? 0.0,
      aiCreditsUsed: (json['aiCreditsUsed'] as num?)?.toInt() ?? 0,
      aiCreditsLimit: (json['aiCreditsLimit'] as num?)?.toInt() ?? 25,
    );
  }
}

class AdminCohortItem {
  const AdminCohortItem({
    required this.id,
    required this.name,
    required this.institution,
    required this.semester,
    this.lecturerIds = const [],
    required this.seatLimit,
    required this.enrolledCount,
    required this.defaultAiCreditLimit,
    required this.status,
  });

  final String id;
  final String name;
  final String institution;
  final String semester;
  final List<String> lecturerIds;
  final int seatLimit;
  final int enrolledCount;
  final int defaultAiCreditLimit;
  final String status;

  factory AdminCohortItem.fromJson(Map<String, dynamic> json) {
    final rawLecturers = json['lecturerIds'] as List<dynamic>? ?? const [];
    return AdminCohortItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      institution: json['institution'] as String? ?? '',
      semester: json['semester'] as String? ?? '',
      lecturerIds: rawLecturers.map((e) => e.toString()).toList(),
      seatLimit: (json['seatLimit'] as num?)?.toInt() ?? 50,
      enrolledCount: (json['enrolledCount'] as num?)?.toInt() ?? 0,
      defaultAiCreditLimit:
          (json['defaultAiCreditLimit'] as num?)?.toInt() ?? 25,
      status: json['status'] as String? ?? 'active',
    );
  }
}

class AdminDrillItem {
  const AdminDrillItem({
    required this.id,
    required this.title,
    required this.type,
    required this.section,
    required this.estimatedMinutes,
    required this.questionIds,
    required this.isOfflineReady,
    required this.status,
  });

  final String id;
  final String title;
  final String type;
  final String section;
  final int estimatedMinutes;
  final List<String> questionIds;
  final bool isOfflineReady;
  final String status;

  factory AdminDrillItem.fromJson(Map<String, dynamic> json) {
    final qIds = (json['questionIds'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    return AdminDrillItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      type: json['type'] as String? ?? 'micro_drill',
      section: json['section'] as String? ?? 'mixed',
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 5,
      questionIds: qIds,
      isOfflineReady: json['isOfflineReady'] as bool? ?? true,
      status: json['status'] as String? ?? 'published',
    );
  }
}

class BandLevelRule {
  const BandLevelRule({
    required this.band,
    required this.cefr,
    required this.label,
    required this.description,
  });

  final double band;
  final String cefr;
  final String label;
  final String description;

  factory BandLevelRule.fromJson(Map<String, dynamic> json) {
    return BandLevelRule(
      band: (json['band'] as num?)?.toDouble() ?? 1.0,
      cefr: json['cefr'] as String? ?? '',
      label: json['label'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'band': band,
    'cefr': cefr,
    'label': label,
    'description': description,
  };
}

class BandConfigModel {
  const BandConfigModel({
    required this.objectiveStep,
    required this.aiBlendWeight,
    required this.levels,
  });

  final double objectiveStep;
  final double aiBlendWeight;
  final List<BandLevelRule> levels;

  factory BandConfigModel.fromJson(Map<String, dynamic> json) {
    final rawLevels = json['levels'] as List<dynamic>? ?? const [];
    return BandConfigModel(
      objectiveStep: (json['objectiveStep'] as num?)?.toDouble() ?? 0.1,
      aiBlendWeight: (json['aiBlendWeight'] as num?)?.toDouble() ?? 0.3,
      levels: rawLevels
          .map((e) => BandLevelRule.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
