import 'dart:io';
import 'package:flutter/foundation.dart';

/// Centralizes environment configuration loaded from the external `../.env` file
/// located outside the repository (`--dart-define-from-file=../.env`).
///
/// Ensures no secrets, credentials, or API keys are hardcoded in source code
/// in compliance with RNF2 Security requirements.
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
      // On mobile device sandbox, compile-time --dart-define-from-file=../.env is used.
    }
    return const <String, String>{};
  }

  /// Base URL for the PostgreSQL-backed custom domain REST API.
  ///
  /// When `udi.tudominio.com` placeholder is still set during local emulator
  /// testing, automatically routes to the local Docker container
  /// (`http://10.0.2.2:8080/api/v1` on Android emulator or `http://localhost:8080/api/v1`).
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

  /// Mailtrap SMTP host loaded from `../.env`.
  static String get mailtrapHost {
    const defined = String.fromEnvironment('MAILTRAP_HOST');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['MAILTRAP_HOST'] ?? 'sandbox.smtp.mailtrap.io';
  }

  /// Mailtrap notification sender email from `../.env`.
  static String get mailtrapFromEmail {
    const defined = String.fromEnvironment('MAILTRAP_FROM_EMAIL');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['MAILTRAP_FROM_EMAIL'] ??
        'udi-notificaciones@escom.ipn.mx';
  }

  /// Default notification address for Jefe de la UDI from `../.env`.
  static String get jefeUdiEmail {
    const defined = String.fromEnvironment('JEFE_UDI_EMAIL');
    if (defined.isNotEmpty) return defined;
    return _externalFileVars['JEFE_UDI_EMAIL'] ?? 'galvandiazmarin@gmail.com';
  }

  /// BCrypt logarithmic cost factor from `../.env`.
  static int get bcryptCost {
    const defined = int.fromEnvironment('BCRYPT_COST', defaultValue: 12);
    final externalVal = int.tryParse(_externalFileVars['BCRYPT_COST'] ?? '');
    return (externalVal ?? defined).clamp(10, 14);
  }
}
