import 'dart:convert';
import 'dart:io';

import 'package:api/db/mongo_schema.dart';
import 'package:crypto/crypto.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

/// Idempotent MVP seed script for TOEFL MongoDB collections.
///
/// Usage (from `apps/api`):
///   dart run ../../scripts/seed_mvp.dart
///
/// Usage (from workspace root):
///   dart --packages=apps/api/.dart_tool/package_config.json scripts/seed_mvp.dart
///
/// Optional flags:
///   --dry-run      Validate `seed_mvp.json` and BSON mapping without connecting to MongoDB.
///   --reset-users  Delete all documents in the `users` collection before seeding.
Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final resetUsers = args.contains('--reset-users');
  final seedFile = File.fromUri(Platform.script.resolve('seed_mvp.json'));
  if (!seedFile.existsSync()) {
    stderr.writeln('Seed file not found: ${seedFile.path}');
    exitCode = 1;
    return;
  }

  final rawJson =
      jsonDecode(await seedFile.readAsString()) as Map<String, dynamic>;
  final cohorts =
      (rawJson['cohorts'] as List<dynamic>).cast<Map<String, dynamic>>();
  final users = (rawJson['users'] as List<dynamic>).cast<Map<String, dynamic>>();
  final mediaAssets =
      (rawJson['media_assets'] as List<dynamic>).cast<Map<String, dynamic>>();
  final questions =
      (rawJson['questions'] as List<dynamic>).cast<Map<String, dynamic>>();
  final drills =
      (rawJson['drills'] as List<dynamic>).cast<Map<String, dynamic>>();

  if (dryRun) {
    // Validate deterministic BSON conversion without touching a database.
    for (final c in cohorts) {
      _toCohortDoc(c);
    }
    for (final u in users) {
      _toUserDoc(u);
    }
    for (final m in mediaAssets) {
      _toMediaAssetDoc(m);
    }
    for (final q in questions) {
      _toQuestionDoc(q);
    }
    for (final d in drills) {
      _toDrillDoc(d);
    }
    stdout.writeln(
      'Dry-run OK: ${cohorts.length} cohort(s), ${users.length} user(s), '
      '${mediaAssets.length} media_asset(s), ${questions.length} question(s), '
      '${drills.length} drill(s) validated.',
    );
    return;
  }

  final mongoUri = _resolveMongoUri();
  final db = await Db.create(mongoUri);
  await db.open();

  try {
    await ensureIndexes(db);

    if (resetUsers) {
      await db.collection(MongoCollections.users).deleteMany(where);
      stdout.writeln(
        'Reset users: deleted all documents in "${MongoCollections.users}".',
      );
    }

    await _upsertById(
      db.collection(MongoCollections.cohorts),
      cohorts.map(_toCohortDoc),
    );
    if (users.isNotEmpty) {
      await _upsertUsersByEmail(
        db.collection(MongoCollections.users),
        users.map(_toUserDoc),
      );
    }
    await _upsertMediaByStorageKey(
      db.collection(MongoCollections.mediaAssets),
      mediaAssets.map(_toMediaAssetDoc),
    );
    await _upsertById(
      db.collection(MongoCollections.questions),
      questions.map(_toQuestionDoc),
    );
    await _upsertById(
      db.collection(MongoCollections.drills),
      drills.map(_toDrillDoc),
    );

    stdout.writeln(
      'Seed completed: ${cohorts.length} cohort(s), ${users.length} user(s), '
      '${mediaAssets.length} media_asset(s), ${questions.length} question(s), '
      '${drills.length} drill(s).',
    );
  } finally {
    await db.close();
  }
}

String _resolveMongoUri() {
  final env = DotEnv(includePlatformEnvironment: true, quiet: true);
  final rootEnv = File.fromUri(Platform.script.resolve('../.env'));
  final apiEnv = File.fromUri(Platform.script.resolve('../apps/api/.env'));
  if (rootEnv.existsSync()) {
    env.load(<String>[rootEnv.path]);
  } else if (apiEnv.existsSync()) {
    env.load(<String>[apiEnv.path]);
  }
  return env['MONGODB_URI'] ??
      Platform.environment['MONGODB_URI'] ??
      'mongodb://localhost:27017/toefly';
}

Future<void> _upsertById(
  DbCollection collection,
  Iterable<Map<String, dynamic>> docs,
) async {
  for (final doc in docs) {
    final id = doc['_id'] as ObjectId;
    await collection.replaceOne(
      where.id(id),
      doc,
      upsert: true,
    );
  }
}

Future<void> _upsertUsersByEmail(
  DbCollection collection,
  Iterable<Map<String, dynamic>> docs,
) async {
  for (final doc in docs) {
    final email = (doc['email'] as String).toLowerCase();
    final id = doc['_id'] as ObjectId;
    final createdAt = doc['createdAt'] as DateTime;
    final mutableFields = Map<String, dynamic>.from(doc)
      ..remove('_id')
      ..remove('createdAt');

    await collection.updateOne(
      where.eq('email', email),
      <String, dynamic>{
        r'$set': mutableFields,
        r'$setOnInsert': <String, dynamic>{
          '_id': id,
          'createdAt': createdAt,
        },
      },
      upsert: true,
    );
  }
}

Future<void> _upsertMediaByStorageKey(
  DbCollection collection,
  Iterable<Map<String, dynamic>> docs,
) async {
  for (final doc in docs) {
    final storageKey = doc['storageKey'] as String;
    final id = doc['_id'] as ObjectId;
    final createdAt = doc['createdAt'] as DateTime;
    final mutableFields = Map<String, dynamic>.from(doc)
      ..remove('_id')
      ..remove('createdAt');

    await collection.updateOne(
      where.eq('storageKey', storageKey),
      <String, dynamic>{
        r'$set': mutableFields,
        r'$setOnInsert': <String, dynamic>{
          '_id': id,
          'createdAt': createdAt,
        },
      },
      upsert: true,
    );
  }
}

ObjectId _oid(String hex) => ObjectId.fromHexString(hex);

DateTime _dt(String iso) => DateTime.parse(iso).toUtc();

String _hashDemoPassword(String password) =>
    sha256.convert(utf8.encode(password)).toString();

Map<String, dynamic> _toCohortDoc(Map<String, dynamic> raw) {
  return <String, dynamic>{
    '_id': _oid(raw['_id'] as String),
    'slug': raw['slug'] as String,
    'name': raw['name'] as String,
    'institution': raw['institution'] as String,
    'semester': raw['semester'] as String,
    'lecturerIds': (raw['lecturerIds'] as List<dynamic>)
        .map((id) => _oid(id as String))
        .toList(),
    'seatLimit': raw['seatLimit'] as int,
    'defaultAiCreditLimit': raw['defaultAiCreditLimit'] as int,
    'status': raw['status'] as String,
    'createdAt': _dt(raw['createdAt'] as String),
  };
}

Map<String, dynamic> _toUserDoc(Map<String, dynamic> raw) {
  final aiCredits = raw['aiCredits'] as Map<String, dynamic>;
  final consent = raw['privacyConsent'] as Map<String, dynamic>;
  final cohortHex = raw['cohortId'] as String?;

  // Ensure demo accounts use a real SHA-256 digest of `ToeflDemo2026!`.
  final passwordHash = (raw['passwordHash'] as String?)?.isNotEmpty == true
      ? _hashDemoPassword('ToeflDemo2026!')
      : _hashDemoPassword('ToeflDemo2026!');

  return <String, dynamic>{
    '_id': _oid(raw['_id'] as String),
    'name': raw['name'] as String,
    'email': (raw['email'] as String).toLowerCase(),
    'passwordHash': passwordHash,
    'role': raw['role'] as String,
    'cohortId': cohortHex == null ? null : _oid(cohortHex),
    'targetBand': (raw['targetBand'] as num).toDouble(),
    'currentBand': (raw['currentBand'] as num).toDouble(),
    'aiCredits': <String, dynamic>{
      'used': aiCredits['used'] as int,
      'limit': aiCredits['limit'] as int,
      'resetAt': _dt(aiCredits['resetAt'] as String),
    },
    'privacyConsent': <String, dynamic>{
      'voiceRetention': consent['voiceRetention'] as bool,
      'campusAnalytics': consent['campusAnalytics'] as bool,
      'updatedAt': _dt(consent['updatedAt'] as String),
    },
    'createdAt': _dt(raw['createdAt'] as String),
  };
}

Map<String, dynamic> _toMediaAssetDoc(Map<String, dynamic> raw) {
  return <String, dynamic>{
    '_id': _oid(raw['_id'] as String),
    'type': raw['type'] as String,
    'storageKey': raw['storageKey'] as String,
    'cdnUrl': raw['cdnUrl'] as String,
    'durationSec': raw['durationSec'] as int?,
    'sizeBytes': raw['sizeBytes'] as int,
    'mimeType': raw['mimeType'] as String,
    'checksum': raw['checksum'] as String,
    'uploadedBy': _oid(raw['uploadedBy'] as String),
    'createdAt': _dt(raw['createdAt'] as String),
  };
}

Map<String, dynamic> _toQuestionDoc(Map<String, dynamic> raw) {
  final mediaHex = raw['mediaAssetId'] as String?;
  return <String, dynamic>{
    '_id': _oid(raw['_id'] as String),
    'slug': raw['slug'] as String,
    'section': raw['section'] as String,
    'subSkill': raw['subSkill'] as String,
    'difficultyBand': (raw['difficultyBand'] as num).toDouble(),
    'prompt': raw['prompt'] as String,
    'passage': raw['passage'] as String?,
    'mediaAssetId': mediaHex == null ? null : _oid(mediaHex),
    'options': (raw['options'] as List<dynamic>)
        .map((o) => Map<String, String>.from(o as Map))
        .toList(),
    'correctAnswer': raw['correctAnswer'],
    'explanation': raw['explanation'] as String,
    'rubricHint': raw['rubricHint'] as String?,
    'status': raw['status'] as String,
    'version': raw['version'] as int,
    'updatedAt': _dt(raw['updatedAt'] as String),
  };
}

Map<String, dynamic> _toDrillDoc(Map<String, dynamic> raw) {
  return <String, dynamic>{
    '_id': _oid(raw['_id'] as String),
    'slug': raw['slug'] as String,
    'title': raw['title'] as String,
    'type': raw['type'] as String,
    'section': raw['section'] as String,
    'estimatedMinutes': raw['estimatedMinutes'] as int,
    'questionIds': (raw['questionIds'] as List<dynamic>)
        .map((id) => _oid(id as String))
        .toList(),
    'isOfflineReady': raw['isOfflineReady'] as bool,
    'status': raw['status'] as String,
    'updatedAt': _dt(raw['updatedAt'] as String),
  };
}
