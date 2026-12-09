import 'dart:io';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:udi_escom_backend/config/env_config.dart';
import 'package:udi_escom_backend/repositories/database_repository.dart';
import 'package:udi_escom_backend/routes/api_router.dart';
import 'package:udi_escom_backend/security/jwt_service.dart';
import 'package:udi_escom_backend/security/password_hasher.dart';
import 'package:udi_escom_backend/services/mailtrap_service.dart';

/// Punto de entrada principal del servidor backend en Dart Shelf para UDI ESCOM.
///
/// Carga la configuración y secretos desde un archivo `.env` externo al
/// repositorio, inicializa la persistencia en PostgreSQL (con respaldo en
/// memoria en entornos locales si PostgreSQL no está disponible) y expone
/// la API REST sobre HTTP.
Future<void> main() async {
  final config = EnvConfig.load();
  // En producción impide iniciar el servidor con secretos de desarrollo o débiles.
  if (config.isProduction &&
      (config.jwtSecret.contains('dev-only') ||
          config.jwtSecret.contains('CAMBIA_ESTE_SECRETO') ||
          config.jwtSecret.length < 32)) {
    stderr.writeln(
      '[UDI-ESCOM FATAL] En producción debes configurar un JWT_SECRET seguro (mínimo 32 caracteres) en .env.',
    );
    exit(1);
  }

  final passwordHasher = PasswordHasher(logRounds: config.bcryptCost);
  final jwtService = JwtService(
    secret: config.jwtSecret,
    expirationHours: config.jwtExpirationHours,
  );

  // Inicializa PostgreSQL y, solo fuera de producción, activa el repositorio en memoria si falla.
  DatabaseRepository repository = PostgresDatabaseRepository(config: config);
  try {
    await repository.initialize();
    stdout.writeln(
      '[UDI-ESCOM] Conectado exitosamente a PostgreSQL (${config.dbHost}:${config.dbPort}/${config.dbName}).',
    );
  } on Object catch (e) {
    if (config.isProduction) {
      stderr.writeln(
        '[UDI-ESCOM FATAL] No se pudo conectar a PostgreSQL en modo producción ($e). Abortando para evitar modo en memoria.',
      );
      exit(1);
    }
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
