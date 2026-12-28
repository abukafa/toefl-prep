import 'package:mongo_dart/mongo_dart.dart';

/// Canonical MongoDB collection names defined by `docs/api_contract.md`.
abstract final class MongoCollections {
  static const String users = 'users';
  static const String cohorts = 'cohorts';
  static const String mediaAssets = 'media_assets';
  static const String questions = 'questions';
  static const String drills = 'drills';
  static const String attempts = 'attempts';
  static const String bandConfigs = 'band_configs';

  static const List<String> all = <String>[
    users,
    cohorts,
    mediaAssets,
    questions,
    drills,
    attempts,
    bandConfigs,
  ];
}

/// Valid user roles for RBAC.
abstract final class UserRoles {
  static const String student = 'student';
  static const String lecturer = 'lecturer';
  static const String admin = 'admin';
}

/// Valid TOEFL question sections.
abstract final class QuestionSections {
  static const String reading = 'reading';
  static const String listening = 'listening';
  static const String speaking = 'speaking';
  static const String writing = 'writing';
  static const String mixed = 'mixed';
}

/// Valid publication statuses for questions, drills, and cohorts.
abstract final class ContentStatus {
  static const String draft = 'draft';
  static const String published = 'published';
  static const String archived = 'archived';
  static const String active = 'active';
}

/// Declarative specification for a MongoDB index.
class MongoIndexSpec {
  const MongoIndexSpec({
    required this.collection,
    required this.keys,
    this.unique = false,
    this.name,
  });

  final String collection;
  final Map<String, dynamic> keys;
  final bool unique;
  final String? name;
}

/// All required indexes across the 6 TOEFL MongoDB collections.
const List<MongoIndexSpec> kMongoIndexSpecs = <MongoIndexSpec>[
  // 3.1 users: { email: 1 } (unique), { cohortId: 1, role: 1 }
  MongoIndexSpec(
    collection: MongoCollections.users,
    keys: <String, dynamic>{'email': 1},
    unique: true,
    name: 'idx_users_email_unique',
  ),
  MongoIndexSpec(
    collection: MongoCollections.users,
    keys: <String, dynamic>{'cohortId': 1, 'role': 1},
    name: 'idx_users_cohort_role',
  ),

  // 3.2 cohorts: { status: 1, institution: 1 }
  MongoIndexSpec(
    collection: MongoCollections.cohorts,
    keys: <String, dynamic>{'status': 1, 'institution': 1},
    name: 'idx_cohorts_status_institution',
  ),

  // 3.3 media_assets: { storageKey: 1 } (unique), { type: 1 }
  MongoIndexSpec(
    collection: MongoCollections.mediaAssets,
    keys: <String, dynamic>{'storageKey': 1},
    unique: true,
    name: 'idx_media_assets_storage_key_unique',
  ),
  MongoIndexSpec(
    collection: MongoCollections.mediaAssets,
    keys: <String, dynamic>{'type': 1},
    name: 'idx_media_assets_type',
  ),

  // 3.4 questions: { status: 1, section: 1, subSkill: 1 }, { difficultyBand: 1 }
  MongoIndexSpec(
    collection: MongoCollections.questions,
    keys: <String, dynamic>{'status': 1, 'section': 1, 'subSkill': 1},
    name: 'idx_questions_status_section_subskill',
  ),
  MongoIndexSpec(
    collection: MongoCollections.questions,
    keys: <String, dynamic>{'difficultyBand': 1},
    name: 'idx_questions_difficulty_band',
  ),

  // 3.5 drills: { status: 1, type: 1, section: 1 }
  MongoIndexSpec(
    collection: MongoCollections.drills,
    keys: <String, dynamic>{'status': 1, 'type': 1, 'section': 1},
    name: 'idx_drills_status_type_section',
  ),

  // 3.6 attempts: { userId: 1, createdAt: -1 }, { cohortId: 1, createdAt: -1 }, { questionId: 1 }
  MongoIndexSpec(
    collection: MongoCollections.attempts,
    keys: <String, dynamic>{'userId': 1, 'createdAt': -1},
    name: 'idx_attempts_user_created_desc',
  ),
  MongoIndexSpec(
    collection: MongoCollections.attempts,
    keys: <String, dynamic>{'cohortId': 1, 'createdAt': -1},
    name: 'idx_attempts_cohort_created_desc',
  ),
  MongoIndexSpec(
    collection: MongoCollections.attempts,
    keys: <String, dynamic>{'questionId': 1},
    name: 'idx_attempts_question',
  ),
];

/// Ensures all required collections and indexes exist in MongoDB.
///
/// Safe to call repeatedly on startup or during seeding (idempotent).
Future<void> ensureIndexes(Db db) async {
  final existingCollections = (await db.getCollectionNames())
      .whereType<String>()
      .toSet();

  for (final name in MongoCollections.all) {
    if (!existingCollections.contains(name)) {
      await db.createCollection(name);
    }
  }

  for (final spec in kMongoIndexSpecs) {
    await db.createIndex(
      spec.collection,
      keys: spec.keys,
      unique: spec.unique,
      name: spec.name,
    );
  }
}

/// Typed representation of a `users` document.
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.passwordHash,
    required this.role,
    required this.cohortId,
    required this.targetBand,
    required this.currentBand,
    this.avatarUrl,
    this.googleSub,
    this.authStatus = 'active',
    required this.aiCredits,
    required this.privacyConsent,
    required this.createdAt,
  });

  factory UserModel.fromDocument(Map<String, dynamic> doc) {
    final createdAtRaw = doc['createdAt'];
    final createdAt = createdAtRaw is DateTime
        ? createdAtRaw.toUtc()
        : DateTime.parse(createdAtRaw as String).toUtc();

    return UserModel(
      id: doc['_id'] as ObjectId,
      name: doc['name'] as String,
      email: (doc['email'] as String).toLowerCase(),
      passwordHash: doc['passwordHash'] as String?,
      role: doc['role'] as String,
      cohortId: doc['cohortId'] as ObjectId?,
      targetBand: (doc['targetBand'] as num).toDouble(),
      currentBand: (doc['currentBand'] as num).toDouble(),
      avatarUrl: doc['avatarUrl'] as String?,
      googleSub: doc['googleSub'] as String?,
      authStatus: (doc['authStatus'] as String?) ?? 'active',
      aiCredits: AiCreditsModel.fromDocument(
        doc['aiCredits'] as Map<String, dynamic>,
      ),
      privacyConsent: PrivacyConsentModel.fromDocument(
        doc['privacyConsent'] as Map<String, dynamic>,
      ),
      createdAt: createdAt,
    );
  }

  final ObjectId id;
  final String name;
  final String email;
  final String? passwordHash;
  final String role;
  final ObjectId? cohortId;
  final double targetBand;
  final double currentBand;
  final String? avatarUrl;
  final String? googleSub;
  final String authStatus;
  final AiCreditsModel aiCredits;
  final PrivacyConsentModel privacyConsent;
  final DateTime createdAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'name': name,
        'email': email.toLowerCase(),
        'passwordHash': passwordHash,
        'role': role,
        'cohortId': cohortId,
        'targetBand': targetBand,
        'currentBand': currentBand,
        'avatarUrl': avatarUrl,
        'googleSub': googleSub,
        'authStatus': authStatus,
        'aiCredits': aiCredits.toDocument(),
        'privacyConsent': privacyConsent.toDocument(),
        'createdAt': createdAt.toUtc(),
      };
}

class AiCreditsModel {
  const AiCreditsModel({
    required this.used,
    required this.limit,
    required this.resetAt,
  });

  factory AiCreditsModel.fromDocument(Map<String, dynamic> doc) {
    final resetAtRaw = doc['resetAt'];
    final resetAt = resetAtRaw is DateTime
        ? resetAtRaw.toUtc()
        : DateTime.parse(resetAtRaw as String).toUtc();

    return AiCreditsModel(
      used: doc['used'] as int,
      limit: doc['limit'] as int,
      resetAt: resetAt,
    );
  }

  final int used;
  final int limit;
  final DateTime resetAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        'used': used,
        'limit': limit,
        'resetAt': resetAt.toUtc(),
      };
}

class PrivacyConsentModel {
  const PrivacyConsentModel({
    required this.voiceRetention,
    required this.campusAnalytics,
    required this.updatedAt,
  });

  factory PrivacyConsentModel.fromDocument(Map<String, dynamic> doc) {
    final updatedAtRaw = doc['updatedAt'];
    final updatedAt = updatedAtRaw is DateTime
        ? updatedAtRaw.toUtc()
        : DateTime.parse(updatedAtRaw as String).toUtc();

    return PrivacyConsentModel(
      voiceRetention: doc['voiceRetention'] as bool,
      campusAnalytics: doc['campusAnalytics'] as bool,
      updatedAt: updatedAt,
    );
  }

  final bool voiceRetention;
  final bool campusAnalytics;
  final DateTime updatedAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        'voiceRetention': voiceRetention,
        'campusAnalytics': campusAnalytics,
        'updatedAt': updatedAt.toUtc(),
      };
}

/// Typed representation of a `cohorts` document.
class CohortModel {
  const CohortModel({
    required this.id,
    required this.name,
    required this.institution,
    required this.semester,
    required this.lecturerIds,
    required this.seatLimit,
    required this.defaultAiCreditLimit,
    required this.status,
    required this.createdAt,
  });

  final ObjectId id;
  final String name;
  final String institution;
  final String semester;
  final List<ObjectId> lecturerIds;
  final int seatLimit;
  final int defaultAiCreditLimit;
  final String status;
  final DateTime createdAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'name': name,
        'institution': institution,
        'semester': semester,
        'lecturerIds': lecturerIds,
        'seatLimit': seatLimit,
        'defaultAiCreditLimit': defaultAiCreditLimit,
        'status': status,
        'createdAt': createdAt.toUtc(),
      };
}

/// Typed representation of a `media_assets` document (metadata only; no binary).
class MediaAssetModel {
  const MediaAssetModel({
    required this.id,
    required this.type,
    required this.storageKey,
    required this.cdnUrl,
    required this.durationSec,
    required this.sizeBytes,
    required this.mimeType,
    required this.checksum,
    required this.uploadedBy,
    required this.createdAt,
  });

  final ObjectId id;
  final String type;
  final String storageKey;
  final String cdnUrl;
  final int? durationSec;
  final int sizeBytes;
  final String mimeType;
  final String checksum;
  final ObjectId uploadedBy;
  final DateTime createdAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'type': type,
        'storageKey': storageKey,
        'cdnUrl': cdnUrl,
        'durationSec': durationSec,
        'sizeBytes': sizeBytes,
        'mimeType': mimeType,
        'checksum': checksum,
        'uploadedBy': uploadedBy,
        'createdAt': createdAt.toUtc(),
      };
}

/// Typed representation of a `questions` document.
class QuestionModel {
  const QuestionModel({
    required this.id,
    required this.section,
    required this.subSkill,
    required this.difficultyBand,
    required this.prompt,
    required this.passage,
    required this.mediaAssetId,
    required this.options,
    required this.correctAnswer,
    required this.explanation,
    required this.rubricHint,
    required this.status,
    required this.version,
    required this.updatedAt,
  });

  final ObjectId id;
  final String section;
  final String subSkill;
  final double difficultyBand;
  final String prompt;
  final String? passage;
  final ObjectId? mediaAssetId;
  final List<Map<String, String>> options;
  final Object? correctAnswer;
  final String explanation;
  final String? rubricHint;
  final String status;
  final int version;
  final DateTime updatedAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'section': section,
        'subSkill': subSkill,
        'difficultyBand': difficultyBand,
        'prompt': prompt,
        'passage': passage,
        'mediaAssetId': mediaAssetId,
        'options': options,
        'correctAnswer': correctAnswer,
        'explanation': explanation,
        'rubricHint': rubricHint,
        'status': status,
        'version': version,
        'updatedAt': updatedAt.toUtc(),
      };
}

/// Typed representation of a `drills` document.
class DrillModel {
  const DrillModel({
    required this.id,
    required this.title,
    required this.type,
    required this.section,
    required this.estimatedMinutes,
    required this.questionIds,
    required this.isOfflineReady,
    required this.status,
    required this.updatedAt,
  });

  final ObjectId id;
  final String title;
  final String type;
  final String section;
  final int estimatedMinutes;
  final List<ObjectId> questionIds;
  final bool isOfflineReady;
  final String status;
  final DateTime updatedAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'title': title,
        'type': type,
        'section': section,
        'estimatedMinutes': estimatedMinutes,
        'questionIds': questionIds,
        'isOfflineReady': isOfflineReady,
        'status': status,
        'updatedAt': updatedAt.toUtc(),
      };
}

/// Typed representation of an `attempts` document.
class AttemptModel {
  const AttemptModel({
    required this.id,
    required this.userId,
    required this.cohortId,
    required this.drillId,
    required this.questionId,
    required this.userResponse,
    required this.isCorrect,
    required this.audioAssetId,
    required this.transcript,
    required this.aiEvaluation,
    required this.lecturerOverride,
    required this.durationSec,
    required this.createdAt,
  });

  final ObjectId id;
  final ObjectId userId;
  final ObjectId? cohortId;
  final ObjectId? drillId;
  final ObjectId questionId;
  final Object? userResponse;
  final bool? isCorrect;
  final ObjectId? audioAssetId;
  final String? transcript;
  final Map<String, dynamic>? aiEvaluation;
  final Map<String, dynamic>? lecturerOverride;
  final int durationSec;
  final DateTime createdAt;

  Map<String, dynamic> toDocument() => <String, dynamic>{
        '_id': id,
        'userId': userId,
        'cohortId': cohortId,
        'drillId': drillId,
        'questionId': questionId,
        'userResponse': userResponse,
        'isCorrect': isCorrect,
        'audioAssetId': audioAssetId,
        'transcript': transcript,
        'aiEvaluation': aiEvaluation,
        'lecturerOverride': lecturerOverride,
        'durationSec': durationSec,
        'createdAt': createdAt.toUtc(),
      };
}
