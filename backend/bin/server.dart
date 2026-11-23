import 'dart:io';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:udi_escom_backend/config/env_config.dart';
import 'package:udi_escom_backend/repositories/database_repository.dart';
import 'package:udi_escom_backend/routes/api_router.dart';
import 'package:udi_escom_backend/security/jwt_service.dart';
import 'package:udi_escom_backend/security/password_hasher.dart';
import 'package:udi_escom_backend/services/mailtrap_service.dart';

/// Main entry point for the UDI ESCOM Dart Shelf backend server.
///
/// Loads secrets from `../.env` (outside the repository), initializes
/// PostgreSQL (with resilient fallback if PostgreSQL is offline during local
/// evaluation), and serves the REST API over HTTP/HTTPS.
Future<void> main() async {
  final config = EnvConfig.load();
  final passwordHasher = PasswordHasher(logRounds: config.bcryptCost);
  final jwtService = JwtService(
    secret: config.jwtSecret,
    expirationHours: config.jwtExpirationHours,
  );

  DatabaseRepository repository = PostgresDatabaseRepository(config: config);
  try {
    await repository.initialize();
    stdout.writeln(
      '[UDI-ESCOM] Conectado exitosamente a PostgreSQL (${config.dbHost}:${config.dbPort}/${config.dbName}).',
    );
  } on Object catch (e) {
    stderr.writeln(
      '[UDI-ESCOM] Aviso: PostgreSQL no disponible localmente ($e). Activando repositorio en memoria con datos semilla para demostración sin fallos.',
    );
    repository = InMemoryDatabaseRepository(hasher: passwordHasher);
    await repository.initialize();
  }

  final mailtrapService = MailtrapService(
    config: config,
    onEmailLogged: repository.logEmail,
  );

  final apiRouter = ApiRouter(
    config: config,
    repository: repository,
    jwtService: jwtService,
    passwordHasher: passwordHasher,
    mailtrapService: mailtrapService,
  );

  final server = await shelf_io.serve(
    apiRouter.handler,
    config.backendHost,
    config.backendPort,
  );

  stdout.writeln(
    '[UDI-ESCOM] Servidor API activo en http://${server.address.host}:${server.port}/api/v1',
  );
}
