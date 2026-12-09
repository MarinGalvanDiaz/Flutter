import 'dart:io';
import 'package:flutter/foundation.dart';

/// Centraliza la configuración de entorno cargada desde el archivo externo `../.env`
/// ubicado fuera del repositorio (`--dart-define-from-file=../.env`).
///
/// Garantiza que no existan secretos, credenciales ni claves API codificadas
/// directamente en el código fuente, cumpliendo con los requisitos de RNF2 Seguridad.
class AppEnv {
  const AppEnv._();

  static final Map<String, String> _externalFileVars = _loadExternalEnvIfAvailable();

  static Map<String, String> _loadExternalEnvIfAvailable() {
    if (kIsWeb) return const <String, String>{};
    try {
      for (final path in const <String>['../.env', '../../.env']) {
        final file = File(path);
        if (file.existsSync()) {
          final map = <String, String>{};
          for (final rawLine in file.readAsStringSync().split(RegExp(r'\r?\n'))) {
            final line = rawLine.trim();
            if (line.isEmpty || line.startsWith('#')) continue;
            final idx = line.indexOf('=');
            if (idx <= 0) continue;
            final key = line.substring(0, idx).trim();
            final value = line.substring(idx + 1).trim();
            map[key] = value;
          }
          return map;
        }
      }
    } on Object {
      // En dispositivos móviles aislados (sandbox), se utilizan las variables inyectadas en compilación mediante --dart-define-from-file=../.env.
    }
    return const <String, String>{};
  }

  /// URL base de la API REST de dominio personalizado respaldada por PostgreSQL.
  ///
  /// Si el valor de marcador `udi.tudominio.com` sigue activo durante pruebas locales
  /// en emulador, redirige automáticamente al contenedor Docker local
  /// (`http://10.0.2.2:8080/api/v1` en emulador Android o `http://localhost:8080/api/v1` en otras plataformas).
  static String get apiBaseUrl {
    const defined = String.fromEnvironment('API_BASE_URL');
    final raw = defined.isNotEmpty
        ? defined
        : (_externalFileVars['API_BASE_URL'] ??
            'http://localhost:8080/api/v1');
    if (raw.contains('udi.tudominio.com')) {
      if (!kIsWeb && Platform.isAndroid) {
        return 'http://10.0.2.2:8080/api/v1';
      }
      return 'http://localhost:8080/api/v1';
    }
    return raw;
  }

  /// Host SMTP de Mailtrap cargado desde `../.env` o mediante `--dart-define`.
  static String get mailtrapHost {
    const defined = String.fromEnvironment('MAILTRAP_HOST');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['MAILTRAP_HOST'] ?? 'sandbox.smtp.mailtrap.io';
  }

  /// Dirección de correo remitente para notificaciones vía Mailtrap desde `../.env`.
  static String get mailtrapFromEmail {
    const defined = String.fromEnvironment('MAILTRAP_FROM_EMAIL');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['MAILTRAP_FROM_EMAIL'] ??
        'udi-notificaciones@escom.ipn.mx';
  }

  /// Dirección de correo predeterminada para notificar al Jefe de la UDI desde `../.env`.
  static String get jefeUdiEmail {
    const defined = String.fromEnvironment('JEFE_UDI_EMAIL');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['JEFE_UDI_EMAIL'] ?? 'galvandiazmarin@gmail.com';
  }

  /// Factor de costo logarítmico de BCrypt cargado desde `../.env` (acotado entre 10 y 14).
  static int get bcryptCost {
    const defined = int.fromEnvironment('BCRYPT_COST', defaultValue: 12);
    final externalVal = int.tryParse(_externalFileVars['BCRYPT_COST'] ?? '');
    return (externalVal ?? defined).clamp(10, 14);
  }
}
