import 'dart:io';

/// Carga y expone las variables de entorno desde un archivo `.env` externo
/// ubicado fuera del repositorio (`../.env` respecto a la raíz del proyecto).
class EnvConfig {
  /// Crea una instancia de [EnvConfig] a partir de un mapa resuelto de variables.
  const EnvConfig._(this._values);

  final Map<String, String> _values;

  /// Carga las variables revisando primero rutas candidatas externas y
  /// combinándolas con [Platform.environment].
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
        // El archivo .env externo tiene prioridad sobre variables previas del contenedor,
        // salvo cuando Docker define explícitamente DB_HOST como 'postgres'.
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

  /// Analiza el contenido de un archivo `.env` estándar y devuelve un mapa clave-valor.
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

  /// Lee una variable de entorno como cadena o devuelve [fallback] si está vacía o ausente.
  String getString(String key, {String fallback = ''}) {
    final val = _values[key];
    if (val == null || val.trim().isEmpty) {
      return fallback;
    }
    return val.trim();
  }

  /// Lee una variable de entorno entera o devuelve [fallback] si no es válida.
  int getInt(String key, {required int fallback}) {
    final raw = _values[key];
    if (raw == null) return fallback;
    return int.tryParse(raw.trim()) ?? fallback;
  }

  /// Lee una variable de entorno booleana (`true`, `1`, `yes`) o devuelve [fallback].
  bool getBool(String key, {bool fallback = false}) {
    final raw = _values[key]?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return fallback;
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Entorno de ejecución actual (`development` o `production`).
  String get environment =>
      getString('ENVIRONMENT', fallback: 'development').toLowerCase();

  /// Indica si el servidor se ejecuta en modo producción.
  bool get isProduction => environment == 'production';

  /// Dirección de enlace (host) para el servidor HTTP en Dart.
  String get backendHost => getString('BACKEND_HOST', fallback: '0.0.0.0');

  /// Puerto de escucha para el servidor HTTP en Dart.
  int get backendPort => getInt('BACKEND_PORT', fallback: 8080);

  /// Dirección del servidor PostgreSQL.
  String get dbHost => getString('DB_HOST', fallback: '127.0.0.1');

  /// Puerto de conexión a PostgreSQL.
  int get dbPort => getInt('DB_PORT', fallback: 5432);

  /// Nombre de la base de datos en PostgreSQL.
  String get dbName => getString('DB_NAME', fallback: 'udi_escom_db');

  /// Usuario de conexión a PostgreSQL.
  String get dbUser => getString('DB_USER', fallback: 'udi_admin');

  /// Contraseña de PostgreSQL cargada desde el `.env` externo.
  String get dbPassword => getString('DB_PASSWORD');

  /// Indica si la conexión a PostgreSQL requiere cifrado SSL/TLS.
  bool get dbUseSsl => getBool('DB_USE_SSL');

  /// Clave secreta utilizada para firmar y verificar tokens JWT.
  String get jwtSecret => getString(
        'JWT_SECRET',
        fallback: 'dev-only-ephemeral-secret-configure-external-env',
      );

  /// Tiempo de vigencia de los tokens JWT en horas.
  int get jwtExpirationHours => getInt('JWT_EXPIRATION_HOURS', fallback: 24);

  /// Factor de costo logarítmico (rondas) para el hash de contraseñas con BCrypt.
  int get bcryptCost => getInt('BCRYPT_COST', fallback: 12);

  /// Servidor SMTP de Mailtrap.
  String get mailtrapHost =>
      getString('MAILTRAP_HOST', fallback: 'sandbox.smtp.mailtrap.io');

  /// Puerto SMTP de Mailtrap.
  int get mailtrapPort => getInt('MAILTRAP_PORT', fallback: 2525);

  /// Usuario SMTP de Mailtrap.
  String get mailtrapUser => getString('MAILTRAP_USER');

  /// Contraseña SMTP de Mailtrap.
  String get mailtrapPass => getString('MAILTRAP_PASS');

  /// Token de la API HTTP de Mailtrap (alternativa prioritaria al envío por SMTP).
  String get mailtrapApiToken => getString('MAILTRAP_API_TOKEN');

  /// Dirección de correo institucional del remitente.
  String get mailtrapFromEmail => getString(
        'MAILTRAP_FROM_EMAIL',
        fallback: 'udi-notificaciones@escom.ipn.mx',
      );

  /// Nombre visible del remitente institucional.
  String get mailtrapFromName => getString(
        'MAILTRAP_FROM_NAME',
        fallback: 'Unidad de Informatica - ESCOM IPN',
      );

  /// Correo electrónico predeterminado del Jefe de la UDI para notificaciones.
  String get jefeUdiEmail =>
      getString('JEFE_UDI_EMAIL', fallback: 'galvandiazmarin@gmail.com');
}
