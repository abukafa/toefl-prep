import 'dart:io';

import 'package:dotenv/dotenv.dart';
import 'package:shelf/shelf_io.dart';

import 'package:api/app.dart';
import 'package:api/repositories/toefl_repository.dart';
import 'package:api/utils/token_service.dart';

Future<void> main(List<String> args) async {
  final env = DotEnv(includePlatformEnvironment: true, quiet: true)..load();

  final mongoUri = env['MONGODB_URI'] ?? Platform.environment['MONGODB_URI'];
  final repository = createToeflRepository(mongoUri: mongoUri);
  await repository.init();

  final jwtSecret = env['JWT_SECRET'] ?? Platform.environment['JWT_SECRET'];
  final tokenService = TokenService(secret: jwtSecret);

  final handler = buildToeflApp(
    repository: repository,
    tokenService: tokenService,
    enableRequestLogging: true,
  );

  final portStr = env['PORT'] ?? Platform.environment['PORT'] ?? '8080';
  final port = int.tryParse(portStr) ?? 8080;
  final server = await serve(handler, InternetAddress.anyIPv4, port);
  print(
    'TOEFL API server listening on http://${server.address.address}:${server.port} '
    '(storage: ${repository is MongoToeflRepository ? 'MongoDB' : 'InMemory'})',
  );
}
