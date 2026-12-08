import 'dart:io';

/// Loads and validates environment variables from the external `.env` file
/// located outside the repository (`../.env` relative to the project root).
class EnvConfig {
  /// Creates an [EnvConfig] from a resolved map of variables.
  const EnvConfig._(this._values);

  final Map<String, String> _values;

  /// Loads variables by checking candidate paths outside the repository first,
  /// and merging with [Platform.environment].
  factory EnvConfig.load({List<String>? candidatePaths}) {
    final merged = <String, String>{...Platform.environment};

    final paths = candidatePaths ??
        <String>[
          Platform.environment['UDI_ENV_PATH'] ?? '',
          '../.env',
          '../../.env',
        ].where((p) => p.isNotEmpty).toList();

    for (final rawPath in paths) {
      final file = File(rawPath);
      if (file.existsSync()) {
        final parsed = parseDotEnv(file.readAsStringSync());
        // External .env file takes priority over stale container environment
        // except for Docker networking overrides (DB_HOST / DB_PORT).
        final dockerDbHost = merged['DB_HOST'];
        merged.addAll(parsed);
        if (dockerDbHost == 'postgres') {
          merged['DB_HOST'] = 'postgres';
        }
        break;
      }
    }

    return EnvConfig._(merged);
  }

  /// Parses standard `.env` file content into a key-value map.
  static Map<String, String> parseDotEnv(String content) {
    final result = <String, String>{};
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) {
        continue;
      }
      final separatorIndex = line.indexOf('=');
      if (separatorIndex <= 0) {
        continue;
      }
      final key = line.substring(0, separatorIndex).trim();
      var value = line.substring(separatorIndex + 1).trim();
      if ((value.startsWith('"') && value.endsWith('"')) ||
          (value.startsWith("'") && value.endsWith("'"))) {
        value = value.substring(1, value.length - 1);
      }
      result[key] = value;
    }
    return result;
  }

  /// Reads a string environment variable or returns [fallback].
  String getString(String key, {String fallback = ''}) {
    final val = _values[key];
    if (val == null || val.trim().isEmpty) {
      return fallback;
    }
    return val.trim();
  }

  /// Reads an integer environment variable or returns [fallback].
  int getInt(String key, {required int fallback}) {
    final raw = _values[key];
    if (raw == null) return fallback;
    return int.tryParse(raw.trim()) ?? fallback;
  }

  /// Reads a boolean environment variable or returns [fallback].
  bool getBool(String key, {bool fallback = false}) {
    final raw = _values[key]?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return fallback;
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Host address for the Dart HTTP server.
  String get backendHost => getString('BACKEND_HOST', fallback: '0.0.0.0');

  /// Port for the Dart HTTP server.
  int get backendPort => getInt('BACKEND_PORT', fallback: 8080);

  /// PostgreSQL host address.
  String get dbHost => getString('DB_HOST', fallback: '127.0.0.1');

  /// PostgreSQL port.
  int get dbPort => getInt('DB_PORT', fallback: 5432);

  /// PostgreSQL database name.
  String get dbName => getString('DB_NAME', fallback: 'udi_escom_db');

  /// PostgreSQL username.
  String get dbUser => getString('DB_USER', fallback: 'udi_admin');

  /// PostgreSQL password loaded from external `.env`.
  String get dbPassword => getString('DB_PASSWORD');

  /// Whether PostgreSQL connection requires SSL/TLS.
  bool get dbUseSsl => getBool('DB_USE_SSL');

  /// Secret key used to sign and verify JWT tokens.
  String get jwtSecret => getString(
        'JWT_SECRET',
        fallback: 'dev-only-ephemeral-secret-configure-external-env',
      );

  /// Token expiration time in hours.
  int get jwtExpirationHours => getInt('JWT_EXPIRATION_HOURS', fallback: 24);

  /// Work factor (log rounds) for BCrypt password hashing.
  int get bcryptCost => getInt('BCRYPT_COST', fallback: 12);

  /// Mailtrap SMTP host.
  String get mailtrapHost =>
      getString('MAILTRAP_HOST', fallback: 'sandbox.smtp.mailtrap.io');

  /// Mailtrap SMTP port.
  int get mailtrapPort => getInt('MAILTRAP_PORT', fallback: 2525);

  /// Mailtrap SMTP username.
  String get mailtrapUser => getString('MAILTRAP_USER');

  /// Mailtrap SMTP password.
  String get mailtrapPass => getString('MAILTRAP_PASS');

  /// Mailtrap HTTP API token (optional alternative to SMTP).
  String get mailtrapApiToken => getString('MAILTRAP_API_TOKEN');

  /// Institutional sender email address.
  String get mailtrapFromEmail => getString(
        'MAILTRAP_FROM_EMAIL',
        fallback: 'udi-notificaciones@escom.ipn.mx',
      );

  /// Institutional sender display name.
  String get mailtrapFromName => getString(
        'MAILTRAP_FROM_NAME',
        fallback: 'Unidad de Informatica - ESCOM IPN',
      );

  /// Default Jefe de la UDI notification email.
  String get jefeUdiEmail =>
      getString('JEFE_UDI_EMAIL', fallback: 'galvandiazmarin@gmail.com');
}
