import 'package:postgres/postgres.dart';

import '../config/env_config.dart';
import '../models/backend_models.dart';
import '../security/password_hasher.dart';

/// Contrato abstracto para las operaciones de persistencia de UDI ESCOM.
abstract class DatabaseRepository {
  /// Inicializa el esquema de base de datos o los datos semilla si es necesario.
  Future<void> initialize();

  /// Busca un usuario activo por su correo electrónico institucional.
  Future<UserRecord?> findUserByEmail(String email);

  /// Busca un usuario activo por su identificador único (`id`).
  Future<UserRecord?> findUserById(String id);

  /// Busca un usuario por su número de boleta o número de empleado.
  Future<UserRecord?> findUserByIdentifier(String identifier);

  /// Crea un nuevo usuario con su contraseña previamente cifrada con BCrypt.
  Future<UserRecord> createUser({
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    String? phone,
    String? avatarUrl,
    bool emailVerified = true,
    bool isApproved = true,
    String? verificationCode,
    DateTime? verificationExpiresAt,
  });

  /// Actualiza los datos de un registro pendiente que aún no verifica su correo
  /// cuando el usuario vuelve a enviar el formulario de registro.
  Future<UserRecord?> updatePendingRegistration({
    required String userId,
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    required String verificationCode,
    required DateTime verificationExpiresAt,
    String? phone,
  });

  /// Almacena un nuevo código de verificación de 6 dígitos para un usuario no verificado.
  Future<UserRecord?> setVerificationCode({
    required String userId,
    required String verificationCode,
    required DateTime verificationExpiresAt,
  });

  /// Marca el correo de un usuario como verificado y limpia el código temporal.
  Future<UserRecord?> markEmailVerified(String userId);

  /// Lista las cuentas `trabajador_udi` que ya verificaron su correo y esperan aprobación del Jefe.
  Future<List<UserRecord>> listPendingWorkerApprovals();

  /// Aprueba una cuenta verificada de `trabajador_udi` (acción exclusiva de `jefe_udi`).
  Future<UserRecord?> approveWorker(String userId);

  /// Almacena el hash de un código temporal de recuperación de contraseña con expiración.
  Future<void> setPasswordResetToken({
    required String userId,
    required String resetTokenHash,
    required DateTime expiresAt,
  });

  /// Actualiza el hash de contraseña del usuario y elimina el token de recuperación.
  Future<UserRecord?> completePasswordReset({
    required String userId,
    required String newPasswordHash,
  });

  /// Actualiza los atributos de perfil editables para un usuario existente.
  Future<UserRecord?> updateUserProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? avatarUrl,
    String? passwordHash,
  });

  /// Lista los usuarios activos y aprobados filtrados por [role], incluyendo su carga de tickets activos.
  Future<List<UserRecord>> listUsersByRole(String role);

  /// Obtiene el correo principal del `jefe_udi` activo para notificaciones, o [fallbackEmail] si no existe.
  Future<String> getPrimaryJefeEmail(String fallbackEmail);

  /// Recupera el estado global del aviso de falla de internet y configuración del sistema.
  Future<SystemAlertRecord> getSystemAlert();

  /// Actualiza el estado global del aviso de falla de internet (solo `jefe_udi`).
  Future<SystemAlertRecord> updateSystemAlert({
    required bool internetOutageActive,
    required String outageMessage,
    required String updatedByUserId,
  });

  /// Lista los tickets visibles para un solicitante según su rol y filtros opcionales.
  Future<List<TicketRecord>> listTickets({
    required String requesterId,
    required String requesterRole,
    String? statusFilter,
    String? typeFilter,
    String? searchQuery,
  });

  /// Busca un ticket individual por su identificador único.
  Future<TicketRecord?> findTicketById(String ticketId);

  /// Busca un ticket por su identificador temporal de cliente (idempotencia en sincronización offline).
  Future<TicketRecord?> findTicketByClientTempId(String clientTempId);

  /// Crea un nuevo reporte de incidencia (ticket).
  Future<TicketRecord> createTicket({
    required String type,
    required String title,
    required String description,
    required UserRecord creator,
    String? clientTempId,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
    bool createdOffline = false,
  });

  /// Actualiza los campos editables de un ticket existente.
  Future<TicketRecord?> updateTicketDetails({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  });

  /// Elimina permanentemente un ticket por su identificador.
  Future<bool> deleteTicket(String ticketId);

  /// Asigna manualmente un ticket a un trabajador de la UDI (`trabajador_udi`).
  Future<TicketRecord?> assignTicketToWorker({
    required String ticketId,
    required UserRecord worker,
    required String actorUserId,
    required String actorName,
    bool isAutoAssigned = false,
  });

  /// Selecciona automáticamente al `trabajador_udi` con menor carga activa
  /// (usando Round-Robin como desempate) y le asigna [ticketId].
  Future<TicketRecord?> autoAssignTicketToLeastLoadedWorker({
    required String ticketId,
    required String actorUserId,
    required String actorName,
  });

  /// Asigna automáticamente todos los tickets pendientes (`abierto`) entre los
  /// trabajadores disponibles, equilibrando la carga activa.
  Future<List<TicketRecord>> autoAssignAllPendingTickets({
    required String actorUserId,
    required String actorName,
  });

  /// Asigna un ticket a un alumno de servicio social (`servicio_social`).
  Future<TicketRecord?> assignTicketToSocialService({
    required String ticketId,
    required UserRecord socialServiceStudent,
    required String actorUserId,
    required String actorName,
  });

  /// Cierra un ticket adjuntando obligatoriamente la fotografía del trabajo terminado.
  Future<TicketRecord?> closeTicket({
    required String ticketId,
    required UserRecord closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  });

  /// Registra un intento de envío de correo en la tabla `email_logs` para auditoría.
  Future<void> logEmail({
    required String eventType,
    required List<String> recipients,
    required String subject,
    required String deliveryStatus,
    String? ticketId,
    String? errorMessage,
  });

  /// Lista los registros recientes de envío de correos para auditoría.
  Future<List<EmailLogRecord>> listEmailLogs();

  /// Elimina permanentemente una cuenta de usuario.
  Future<bool> deleteUser(String userId);

  /// Cambia el rol de un usuario (por ejemplo, promover un `alumno` a `servicio_social`).
  Future<UserRecord?> changeUserRole({
    required String targetUserId,
    required String newRole,
  });

  /// Lista los alumnos y prestadores de servicio social (`alumno` y `servicio_social`) para gestión de roles.
  Future<List<UserRecord>> listStudentsAndSocialService({String? searchQuery});

  /// Verifica si ya existe un reporte activo (no cerrado) para el mismo laboratorio y equipo.
  Future<TicketRecord?> findActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  });

  /// Designa al único `trabajador_udi` autorizado por el Jefe para registrar horas de servicio social.
  Future<SystemAlertRecord> setDesignatedHoursWorker({
    required UserRecord worker,
    required String updatedByUserId,
  });

  /// Marca un ticket con solicitud de apoyo hacia otro personal de la UDI y lo pasa a `en_proceso`.
  Future<TicketRecord?> requestHelpOnTicket({
    required String ticketId,
    required UserRecord requester,
    required String notes,
  });

  /// Registra horas de servicio social a partir de las marcas de entrada y salida (`checkIn` / `checkOut`).
  Future<SocialServiceHourRecord> recordSocialServiceHours({
    required UserRecord student,
    required UserRecord recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  });

  /// Actualiza un registro existente de horas de servicio social recalculando el total de horas.
  Future<SocialServiceHourRecord?> updateSocialServiceHourRecord({
    required String recordId,
    required DateTime checkIn,
    required DateTime checkOut,
    required String updatedByName,
    String activityDescription = '',
  });

  /// Elimina un registro de horas de servicio social por su identificador.
  Future<SocialServiceHourRecord?> deleteSocialServiceHourRecord(
    String recordId,
  );

  /// Lista los registros de horas de servicio social (filtrados por [studentId] si se especifica).
  Future<List<SocialServiceHourRecord>> listSocialServiceHours({
    String? studentId,
  });

  /// Calcula el total de horas acumuladas para [studentId].
  Future<double> getStudentTotalHours(String studentId);

  /// Lista la ocupación dicotómica de los 12 laboratorios y 9 bloques horarios para [recordDate] (`YYYY-MM-DD`).
  Future<List<LaboratorySlotOccupancyRecord>> listLaboratoryOccupancyForDate(
    String recordDate,
  );

  /// Establece la ocupación dicotómica (`isOccupied`) de un laboratorio en [recordDate] y [hourSlot].
  Future<LaboratorySlotOccupancyRecord> setLaboratorySlotOccupancy({
    required String labCode,
    required String recordDate,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
  });
}

/// Implementación en PostgreSQL de [DatabaseRepository] para entornos productivos.
class PostgresDatabaseRepository implements DatabaseRepository {
  /// Crea una instancia de [PostgresDatabaseRepository] a partir de [EnvConfig].
  PostgresDatabaseRepository({required this.config});

  final EnvConfig config;
  PostgreSQLConnection? _connection;
  int _roundRobinCursor = 0;

  /// Devuelve la conexión activa a PostgreSQL o lanza [StateError] si no está abierta.
  PostgreSQLConnection get _db {
    final conn = _connection;
    if (conn == null || conn.isClosed) {
      throw StateError('La conexión a PostgreSQL no está abierta.');
    }
    return conn;
  }

  @override
  Future<void> initialize() async {
    final conn = PostgreSQLConnection(
      config.dbHost,
      config.dbPort,
      config.dbName,
      username: config.dbUser,
      password: config.dbPassword,
      useSSL: config.dbUseSsl,
    );
    await conn.open();
    _connection = conn;
    await _ensureSchemaAndSeedData();
  }

  /// Crea las tablas e índices idempotentes, aplica migraciones incrementales
  /// de columnas y siembra los usuarios y parámetros iniciales si la tabla está vacía.
  Future<void> _ensureSchemaAndSeedData() async {
    await _db.execute('''
      CREATE TABLE IF NOT EXISTS users (
          id VARCHAR(64) PRIMARY KEY,
          identifier VARCHAR(32) UNIQUE NOT NULL,
          full_name VARCHAR(150) NOT NULL,
          email VARCHAR(150) UNIQUE NOT NULL,
          password_hash VARCHAR(255) NOT NULL,
          role VARCHAR(32) NOT NULL CHECK (
              role IN ('jefe_udi', 'trabajador_udi', 'servicio_social', 'alumno')
          ),
          avatar_url TEXT,
          phone VARCHAR(30),
          is_active BOOLEAN NOT NULL DEFAULT TRUE,
          reset_token_hash VARCHAR(255),
          reset_token_expires_at TIMESTAMPTZ,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');

    await _db.execute('''
      CREATE TABLE IF NOT EXISTS system_alerts (
          id INTEGER PRIMARY KEY DEFAULT 1 CHECK (id = 1),
          internet_outage_active BOOLEAN NOT NULL DEFAULT FALSE,
          outage_message TEXT NOT NULL DEFAULT 'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.',
          updated_by VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');

    await _db.execute('''
      CREATE TABLE IF NOT EXISTS tickets (
          id VARCHAR(64) PRIMARY KEY,
          folio VARCHAR(32) UNIQUE NOT NULL,
          client_temp_id VARCHAR(64) UNIQUE,
          type VARCHAR(32) NOT NULL CHECK (
              type IN ('mal_funcionamiento', 'perdida_correo')
          ),
          status VARCHAR(32) NOT NULL DEFAULT 'abierto' CHECK (
              status IN (
                  'abierto',
                  'asignado_trabajador',
                  'asignado_servicio',
                  'en_proceso',
                  'cerrado'
              )
          ),
          title VARCHAR(200) NOT NULL,
          description TEXT NOT NULL,
          laboratory VARCHAR(100),
          equipment_code VARCHAR(64),
          institutional_email_requested BOOLEAN NOT NULL DEFAULT FALSE,
          problem_photo_base64 TEXT,
          resolution_photo_base64 TEXT,
          resolution_notes TEXT,
          created_by_id VARCHAR(64) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          created_by_name VARCHAR(150) NOT NULL,
          created_by_email VARCHAR(150) NOT NULL,
          created_by_boleta VARCHAR(32) NOT NULL,
          assigned_worker_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
          assigned_worker_name VARCHAR(150),
          assigned_social_service_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
          assigned_social_service_name VARCHAR(150),
          closed_by_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
          closed_by_name VARCHAR(150),
          closed_by_email VARCHAR(150),
          created_offline BOOLEAN NOT NULL DEFAULT FALSE,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          assigned_at TIMESTAMPTZ,
          closed_at TIMESTAMPTZ,
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');

    await _db.execute('''
      CREATE TABLE IF NOT EXISTS email_logs (
          id SERIAL PRIMARY KEY,
          ticket_id VARCHAR(64) REFERENCES tickets(id) ON DELETE SET NULL,
          event_type VARCHAR(64) NOT NULL,
          recipients TEXT NOT NULL,
          subject VARCHAR(255) NOT NULL,
          delivery_status VARCHAR(32) NOT NULL,
          error_message TEXT,
          sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    ''');

    await _db.execute('''
      ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verified BOOLEAN NOT NULL DEFAULT TRUE;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS is_approved BOOLEAN NOT NULL DEFAULT TRUE;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS verification_code VARCHAR(16);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS verification_expires_at TIMESTAMPTZ;
    ''');

    await _db.execute('''
      ALTER TABLE system_alerts ADD COLUMN IF NOT EXISTS designated_hours_worker_id VARCHAR(64);
      ALTER TABLE system_alerts ADD COLUMN IF NOT EXISTS designated_hours_worker_name VARCHAR(150);
    ''');

    await _db.execute('''
      ALTER TABLE tickets ADD COLUMN IF NOT EXISTS help_requested BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE tickets ADD COLUMN IF NOT EXISTS help_request_notes TEXT;
      ALTER TABLE tickets ADD COLUMN IF NOT EXISTS help_requested_by_name VARCHAR(150);
    ''');

    await _db.execute('''
      CREATE TABLE IF NOT EXISTS social_service_hours (
          id VARCHAR(64) PRIMARY KEY,
          student_id VARCHAR(64) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          student_name VARCHAR(150) NOT NULL,
          student_boleta VARCHAR(32) NOT NULL,
          recorded_by_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
          recorded_by_name VARCHAR(150) NOT NULL,
          check_in TIMESTAMPTZ NOT NULL DEFAULT NOW() - INTERVAL '4 hours',
          check_out TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          hours NUMERIC(6,2) NOT NULL CHECK (hours > 0 AND hours <= 24),
          activity_description TEXT NOT NULL DEFAULT '',
          work_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      ALTER TABLE social_service_hours ADD COLUMN IF NOT EXISTS check_in TIMESTAMPTZ NOT NULL DEFAULT NOW() - INTERVAL '4 hours';
      ALTER TABLE social_service_hours ADD COLUMN IF NOT EXISTS check_out TIMESTAMPTZ NOT NULL DEFAULT NOW();
    ''');

    await _db.execute('''
      CREATE TABLE IF NOT EXISTS laboratory_hourly_occupancy (
          id VARCHAR(128) PRIMARY KEY,
          lab_code VARCHAR(16) NOT NULL,
          lab_name VARCHAR(120) NOT NULL,
          record_date VARCHAR(10) NOT NULL,
          hour_slot VARCHAR(32) NOT NULL,
          is_occupied BOOLEAN NOT NULL DEFAULT FALSE,
          updated_by_name VARCHAR(150),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          UNIQUE (lab_code, record_date, hour_slot)
      );
    ''');

    final countRes = await _db.query('SELECT COUNT(*) FROM users');
    final userCount = (countRes.first.first as num?)?.toInt() ?? 0;
    if (userCount == 0) {
      final hasher = PasswordHasher(logRounds: config.bcryptCost);
      final defaultHash = hasher.hashPassword('EscomUdi2027!');
      final seedUsers = <Map<String, String>>[
        <String, String>{
          'id': 'usr_jefe_1',
          'identifier': 'EMP-UDI-001',
          'fullName': 'José Fausto Romero Lujambio',
          'email': 'galvandiazmarin@gmail.com',
          'role': UserRoles.jefeUdi,
          'phone': '5557296000 ext 52001',
        },
        <String, String>{
          'id': 'usr_trab_1',
          'identifier': 'EMP-UDI-101',
          'fullName': 'Ing. Carlos Méndez (Trabajador UDI)',
          'email': 'carlos.udi@escom.ipn.mx',
          'role': UserRoles.trabajadorUdi,
          'phone': '5557296000 ext 52011',
        },
        <String, String>{
          'id': 'usr_trab_2',
          'identifier': 'EMP-UDI-102',
          'fullName': 'Ing. Laura Gómez (Trabajadora UDI)',
          'email': 'laura.udi@escom.ipn.mx',
          'role': UserRoles.trabajadorUdi,
          'phone': '5557296000 ext 52012',
        },
        <String, String>{
          'id': 'usr_ss_1',
          'identifier': '2022630101',
          'fullName': 'Diego Hernández (Servicio Social UDI)',
          'email': 'dhernandez2201@alumno.ipn.mx',
          'role': UserRoles.servicioSocial,
          'phone': '5512345678',
        },
        <String, String>{
          'id': 'usr_ss_2',
          'identifier': '2022630102',
          'fullName': 'Valeria Torres (Servicio Social UDI)',
          'email': 'vtorres2202@alumno.ipn.mx',
          'role': UserRoles.servicioSocial,
          'phone': '5587654321',
        },
        <String, String>{
          'id': 'usr_alum_1',
          'identifier': '2024630555',
          'fullName': 'Alejandro Ramírez (Alumno ESCOM)',
          'email': 'aramirez2405@alumno.ipn.mx',
          'role': UserRoles.alumno,
          'phone': '5544332211',
        },
      ];

      for (final u in seedUsers) {
        await _db.query(
          '''
          INSERT INTO users (id, identifier, full_name, email, password_hash, role, phone, email_verified, is_approved, created_at, updated_at)
          VALUES (@id, @identifier, @fullName, @email, @hash, @role, @phone, TRUE, TRUE, NOW(), NOW())
          ON CONFLICT (id) DO NOTHING
          ''',
          substitutionValues: <String, Object?>{
            'id': u['id'],
            'identifier': u['identifier'],
            'fullName': u['fullName'],
            'email': u['email'],
            'hash': defaultHash,
            'role': u['role'],
            'phone': u['phone'],
          },
        );
      }
    }

    // Garantiza que la cuenta del Jefe de la UDI administrada en BD conserve la identidad oficial.
    await _db.execute('''
      UPDATE users
      SET full_name = 'José Fausto Romero Lujambio',
          email = 'galvandiazmarin@gmail.com',
          email_verified = TRUE,
          is_approved = TRUE,
          updated_at = NOW()
      WHERE role = 'jefe_udi'
        AND (id = 'usr_jefe_1' OR LOWER(email) = 'jefe.udi@escom.ipn.mx');
    ''');

    final hasTrab1Res = await _db.query(
      "SELECT COUNT(*) FROM users WHERE id = 'usr_trab_1'",
    );
    final hasTrab1 = ((hasTrab1Res.first.first as num?)?.toInt() ?? 0) > 0;

    await _db.query(
      '''
      INSERT INTO system_alerts (
        id, internet_outage_active, outage_message,
        designated_hours_worker_id, designated_hours_worker_name
      )
      VALUES (
        1,
        FALSE,
        'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.',
        @workerId,
        @workerName
      )
      ON CONFLICT (id) DO UPDATE
      SET designated_hours_worker_id = COALESCE(system_alerts.designated_hours_worker_id, @workerId),
          designated_hours_worker_name = COALESCE(system_alerts.designated_hours_worker_name, @workerName)
      ''',
      substitutionValues: <String, Object?>{
        'workerId': hasTrab1 ? 'usr_trab_1' : null,
        'workerName': hasTrab1 ? 'Ing. Carlos Méndez (Trabajador UDI)' : null,
      },
    );
  }

  @override
  Future<UserRecord?> findUserByEmail(String email) async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT u.*,
        (SELECT COUNT(*) FROM tickets t
         WHERE (t.assigned_worker_id = u.id OR t.assigned_social_service_id = u.id)
           AND t.status <> 'cerrado') AS active_count
      FROM users u
      WHERE LOWER(u.email) = LOWER(@email) AND u.is_active = TRUE
      LIMIT 1
      ''',
      substitutionValues: <String, Object?>{'email': email.trim()},
    );
    if (rows.isEmpty) return null;
    return _mapUserRow(rows.first);
  }

  @override
  Future<UserRecord?> findUserById(String id) async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT u.*,
        (SELECT COUNT(*) FROM tickets t
         WHERE (t.assigned_worker_id = u.id OR t.assigned_social_service_id = u.id)
           AND t.status <> 'cerrado') AS active_count
      FROM users u
      WHERE u.id = @id AND u.is_active = TRUE
      LIMIT 1
      ''',
      substitutionValues: <String, Object?>{'id': id},
    );
    if (rows.isEmpty) return null;
    return _mapUserRow(rows.first);
  }

  @override
  Future<UserRecord?> findUserByIdentifier(String identifier) async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT u.*, 0 AS active_count
      FROM users u
      WHERE LOWER(u.identifier) = LOWER(@identifier)
      LIMIT 1
      ''',
      substitutionValues: <String, Object?>{'identifier': identifier.trim()},
    );
    if (rows.isEmpty) return null;
    return _mapUserRow(rows.first);
  }

  @override
  Future<UserRecord> createUser({
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    String? phone,
    String? avatarUrl,
    bool emailVerified = true,
    bool isApproved = true,
    String? verificationCode,
    DateTime? verificationExpiresAt,
  }) async {
    final id = 'usr_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now().toUtc();
    await _db.query(
      '''
      INSERT INTO users (
        id, identifier, full_name, email, password_hash, role, phone, avatar_url,
        email_verified, is_approved, verification_code, verification_expires_at,
        created_at, updated_at
      )
      VALUES (
        @id, @identifier, @fullName, @email, @passwordHash, @role, @phone, @avatarUrl,
        @emailVerified, @isApproved, @verificationCode, @verificationExpiresAt,
        @now, @now
      )
      ''',
      substitutionValues: <String, Object?>{
        'id': id,
        'identifier': identifier.trim(),
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'passwordHash': passwordHash,
        'role': role,
        'phone': phone,
        'avatarUrl': avatarUrl,
        'emailVerified': emailVerified,
        'isApproved': isApproved,
        'verificationCode': verificationCode,
        'verificationExpiresAt': verificationExpiresAt?.toUtc(),
        'now': now,
      },
    );
    return UserRecord(
      id: id,
      identifier: identifier.trim(),
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      passwordHash: passwordHash,
      role: role,
      phone: phone,
      avatarUrl: avatarUrl,
      emailVerified: emailVerified,
      isApproved: isApproved,
      verificationCode: verificationCode,
      verificationExpiresAt: verificationExpiresAt?.toUtc(),
      createdAt: now,
    );
  }

  @override
  Future<UserRecord?> updatePendingRegistration({
    required String userId,
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    required String verificationCode,
    required DateTime verificationExpiresAt,
    String? phone,
  }) async {
    final isApproved = role != UserRoles.trabajadorUdi;
    await _db.query(
      '''
      UPDATE users
      SET identifier = @identifier,
          full_name = @fullName,
          email = @email,
          password_hash = @passwordHash,
          role = @role,
          phone = @phone,
          email_verified = FALSE,
          is_approved = @isApproved,
          verification_code = @verificationCode,
          verification_expires_at = @verificationExpiresAt,
          updated_at = NOW()
      WHERE id = @id AND email_verified = FALSE
      ''',
      substitutionValues: <String, Object?>{
        'id': userId,
        'identifier': identifier.trim(),
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'passwordHash': passwordHash,
        'role': role,
        'phone': phone,
        'isApproved': isApproved,
        'verificationCode': verificationCode,
        'verificationExpiresAt': verificationExpiresAt.toUtc(),
      },
    );
    return findUserById(userId);
  }

  @override
  Future<void> setPasswordResetToken({
    required String userId,
    required String resetTokenHash,
    required DateTime expiresAt,
  }) async {
    await _db.query(
      '''
      UPDATE users
      SET reset_token_hash = @hash,
          reset_token_expires_at = @expiresAt,
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': userId,
        'hash': resetTokenHash,
        'expiresAt': expiresAt.toUtc(),
      },
    );
  }

  @override
  Future<UserRecord?> completePasswordReset({
    required String userId,
    required String newPasswordHash,
  }) async {
    await _db.query(
      '''
      UPDATE users
      SET password_hash = @passwordHash,
          reset_token_hash = NULL,
          reset_token_expires_at = NULL,
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': userId,
        'passwordHash': newPasswordHash,
      },
    );
    return findUserById(userId);
  }

  @override
  Future<UserRecord?> setVerificationCode({
    required String userId,
    required String verificationCode,
    required DateTime verificationExpiresAt,
  }) async {
    await _db.query(
      '''
      UPDATE users
      SET verification_code = @code,
          verification_expires_at = @expiresAt,
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': userId,
        'code': verificationCode,
        'expiresAt': verificationExpiresAt.toUtc(),
      },
    );
    return findUserById(userId);
  }

  @override
  Future<UserRecord?> markEmailVerified(String userId) async {
    await _db.query(
      '''
      UPDATE users
      SET email_verified = TRUE,
          verification_code = NULL,
          verification_expires_at = NULL,
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{'id': userId},
    );
    return findUserById(userId);
  }

  @override
  Future<List<UserRecord>> listPendingWorkerApprovals() async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT u.*, 0 AS active_count
      FROM users u
      WHERE u.role = 'trabajador_udi'
        AND u.is_active = TRUE
        AND u.email_verified = TRUE
        AND u.is_approved = FALSE
      ORDER BY u.created_at ASC
      ''',
    );
    return rows.map(_mapUserRow).toList();
  }

  @override
  Future<UserRecord?> approveWorker(String userId) async {
    await _db.query(
      '''
      UPDATE users
      SET is_approved = TRUE,
          updated_at = NOW()
      WHERE id = @id
        AND role = 'trabajador_udi'
        AND email_verified = TRUE
      ''',
      substitutionValues: <String, Object?>{'id': userId},
    );
    return findUserById(userId);
  }

  @override
  Future<UserRecord?> updateUserProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? avatarUrl,
    String? passwordHash,
  }) async {
    final current = await findUserById(userId);
    if (current == null) return null;

    final updatedName = fullName?.trim().isNotEmpty == true
        ? fullName!.trim()
        : current.fullName;
    final updatedPhone = phone ?? current.phone;
    final updatedAvatar = avatarUrl ?? current.avatarUrl;
    final updatedHash = passwordHash ?? current.passwordHash;

    await _db.query(
      '''
      UPDATE users
      SET full_name = @fullName,
          phone = @phone,
          avatar_url = @avatarUrl,
          password_hash = @passwordHash,
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': userId,
        'fullName': updatedName,
        'phone': updatedPhone,
        'avatarUrl': updatedAvatar,
        'passwordHash': updatedHash,
      },
    );

    return findUserById(userId);
  }

  @override
  Future<List<UserRecord>> listUsersByRole(String role) async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT u.*,
        (SELECT COUNT(*) FROM tickets t
         WHERE (t.assigned_worker_id = u.id OR t.assigned_social_service_id = u.id)
           AND t.status <> 'cerrado') AS active_count
      FROM users u
      WHERE u.role = @role
        AND u.is_active = TRUE
        AND u.email_verified = TRUE
        AND u.is_approved = TRUE
      ORDER BY active_count ASC, u.full_name ASC
      ''',
      substitutionValues: <String, Object?>{'role': role},
    );
    return rows.map(_mapUserRow).toList();
  }

  @override
  Future<String> getPrimaryJefeEmail(String fallbackEmail) async {
    final jefes = await listUsersByRole(UserRoles.jefeUdi);
    if (jefes.isNotEmpty) {
      return jefes.first.email;
    }
    return fallbackEmail;
  }

  @override
  Future<SystemAlertRecord> getSystemAlert() async {
    final rows = await _db.mappedResultsQuery(
      'SELECT * FROM system_alerts WHERE id = 1 LIMIT 1',
    );
    if (rows.isEmpty) {
      return SystemAlertRecord(
        internetOutageActive: false,
        outageMessage:
            'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla.',
        designatedHoursWorkerId: 'usr_trab_1',
        designatedHoursWorkerName: 'Ing. Carlos Méndez (Trabajador UDI)',
        updatedAt: DateTime.now().toUtc(),
      );
    }
    final map = rows.first['system_alerts'] ?? rows.first.values.first;
    return SystemAlertRecord(
      internetOutageActive: map['internet_outage_active'] as bool? ?? false,
      outageMessage: map['outage_message'] as String? ?? '',
      updatedBy: map['updated_by'] as String?,
      designatedHoursWorkerId:
          map['designated_hours_worker_id'] as String? ?? 'usr_trab_1',
      designatedHoursWorkerName:
          map['designated_hours_worker_name'] as String? ??
              'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: (map['updated_at'] as DateTime?)?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  @override
  Future<SystemAlertRecord> setDesignatedHoursWorker({
    required UserRecord worker,
    required String updatedByUserId,
  }) async {
    await _db.query(
      '''
      UPDATE system_alerts
      SET designated_hours_worker_id = @workerId,
          designated_hours_worker_name = @workerName,
          updated_by = @updatedBy,
          updated_at = NOW()
      WHERE id = 1
      ''',
      substitutionValues: <String, Object?>{
        'workerId': worker.id,
        'workerName': worker.fullName,
        'updatedBy': updatedByUserId,
      },
    );
    return getSystemAlert();
  }

  @override
  Future<SystemAlertRecord> updateSystemAlert({
    required bool internetOutageActive,
    required String outageMessage,
    required String updatedByUserId,
  }) async {
    await _db.query(
      '''
      INSERT INTO system_alerts (id, internet_outage_active, outage_message, updated_by, updated_at)
      VALUES (1, @active, @msg, @updatedBy, NOW())
      ON CONFLICT (id) DO UPDATE
      SET internet_outage_active = @active,
          outage_message = @msg,
          updated_by = @updatedBy,
          updated_at = NOW()
      ''',
      substitutionValues: <String, Object?>{
        'active': internetOutageActive,
        'msg': outageMessage,
        'updatedBy': updatedByUserId,
      },
    );
    return getSystemAlert();
  }

  @override
  Future<List<TicketRecord>> listTickets({
    required String requesterId,
    required String requesterRole,
    String? statusFilter,
    String? typeFilter,
    String? searchQuery,
  }) async {
    final conditions = <String>['1 = 1'];
    final values = <String, Object?>{};

    // Aplica visibilidad por rol: alumno ve sus reportes; trabajador/servicio ve los asignados; jefe ve todos.
    if (requesterRole == UserRoles.alumno) {
      conditions.add('created_by_id = @requesterId');
      values['requesterId'] = requesterId;
    } else if (requesterRole == UserRoles.trabajadorUdi) {
      conditions.add('assigned_worker_id = @requesterId');
      values['requesterId'] = requesterId;
    } else if (requesterRole == UserRoles.servicioSocial) {
      conditions.add('assigned_social_service_id = @requesterId');
      values['requesterId'] = requesterId;
    }

    if (statusFilter != null && statusFilter.isNotEmpty) {
      conditions.add('status = @status');
      values['status'] = statusFilter;
    }
    if (typeFilter != null && typeFilter.isNotEmpty) {
      conditions.add('type = @type');
      values['type'] = typeFilter;
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      conditions.add(
        '(LOWER(folio) LIKE @q OR LOWER(title) LIKE @q OR LOWER(description) LIKE @q OR LOWER(created_by_boleta) LIKE @q)',
      );
      values['q'] = '%${searchQuery.trim().toLowerCase()}%';
    }

    final sql = '''
      SELECT * FROM tickets
      WHERE ${conditions.join(' AND ')}
      ORDER BY created_at DESC
    ''';

    final rows = await _db.mappedResultsQuery(sql, substitutionValues: values);
    return rows.map(_mapTicketRow).toList();
  }

  @override
  Future<TicketRecord?> findTicketById(String ticketId) async {
    final rows = await _db.mappedResultsQuery(
      'SELECT * FROM tickets WHERE id = @id LIMIT 1',
      substitutionValues: <String, Object?>{'id': ticketId},
    );
    if (rows.isEmpty) return null;
    return _mapTicketRow(rows.first);
  }

  @override
  Future<TicketRecord?> findTicketByClientTempId(String clientTempId) async {
    final rows = await _db.mappedResultsQuery(
      'SELECT * FROM tickets WHERE client_temp_id = @tempId LIMIT 1',
      substitutionValues: <String, Object?>{'tempId': clientTempId},
    );
    if (rows.isEmpty) return null;
    return _mapTicketRow(rows.first);
  }

  @override
  Future<TicketRecord> createTicket({
    required String type,
    required String title,
    required String description,
    required UserRecord creator,
    String? clientTempId,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
    bool createdOffline = false,
  }) async {
    // Garantiza idempotencia en sincronización offline devolviendo el ticket existente si ya llegó clientTempId.
    if (clientTempId != null && clientTempId.isNotEmpty) {
      final existing = await findTicketByClientTempId(clientTempId);
      if (existing != null) return existing;
    }

    final now = DateTime.now().toUtc();
    final id = 'tkt_${now.microsecondsSinceEpoch}';
    final suffix = (now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0');
    final folio = 'UDI-${now.year}-$suffix';
    final isEmailRequest = type == TicketTypes.perdidaCorreo;

    await _db.query(
      '''
      INSERT INTO tickets (
        id, folio, client_temp_id, type, status, title, description,
        laboratory, equipment_code, institutional_email_requested,
        problem_photo_base64, created_by_id, created_by_name,
        created_by_email, created_by_boleta, created_offline,
        created_at, updated_at
      ) VALUES (
        @id, @folio, @clientTempId, @type, 'abierto', @title, @description,
        @laboratory, @equipmentCode, @isEmailRequest,
        @problemPhotoBase64, @createdById, @createdByName,
        @createdByEmail, @createdByBoleta, @createdOffline,
        @now, @now
      )
      ''',
      substitutionValues: <String, Object?>{
        'id': id,
        'folio': folio,
        'clientTempId': clientTempId,
        'type': type,
        'title': title,
        'description': description,
        'laboratory': laboratory,
        'equipmentCode': equipmentCode,
        'isEmailRequest': isEmailRequest,
        'problemPhotoBase64': problemPhotoBase64,
        'createdById': creator.id,
        'createdByName': creator.fullName,
        'createdByEmail': creator.email,
        'createdByBoleta': creator.identifier,
        'createdOffline': createdOffline,
        'now': now,
      },
    );

    return (await findTicketById(id))!;
  }

  @override
  Future<TicketRecord?> updateTicketDetails({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    await _db.query(
      '''
      UPDATE tickets
      SET title = @title,
          description = @description,
          laboratory = @laboratory,
          equipment_code = @equipmentCode,
          problem_photo_base64 = COALESCE(@problemPhotoBase64, problem_photo_base64),
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': ticketId,
        'title': title,
        'description': description,
        'laboratory': laboratory,
        'equipmentCode': equipmentCode,
        'problemPhotoBase64': problemPhotoBase64,
      },
    );
    return findTicketById(ticketId);
  }

  @override
  Future<bool> deleteTicket(String ticketId) async {
    final affected = await _db.execute(
      'DELETE FROM tickets WHERE id = @id',
      substitutionValues: <String, Object?>{'id': ticketId},
    );
    return affected > 0;
  }

  @override
  Future<TicketRecord?> assignTicketToWorker({
    required String ticketId,
    required UserRecord worker,
    required String actorUserId,
    required String actorName,
    bool isAutoAssigned = false,
  }) async {
    await _db.query(
      '''
      UPDATE tickets
      SET assigned_worker_id = @workerId,
          assigned_worker_name = @workerName,
          status = CASE WHEN status = 'abierto' THEN 'asignado_trabajador' ELSE status END,
          assigned_at = COALESCE(assigned_at, NOW()),
          updated_at = NOW()
      WHERE id = @id AND status <> 'cerrado'
      ''',
      substitutionValues: <String, Object?>{
        'id': ticketId,
        'workerId': worker.id,
        'workerName': worker.fullName,
      },
    );
    return findTicketById(ticketId);
  }

  @override
  Future<TicketRecord?> autoAssignTicketToLeastLoadedWorker({
    required String ticketId,
    required String actorUserId,
    required String actorName,
  }) async {
    final workers = await listUsersByRole(UserRoles.trabajadorUdi);
    if (workers.isEmpty) return null;

    // Desempata trabajadores con la misma carga mínima usando un cursor Round-Robin.
    final minLoad = workers
        .map((w) => w.activeAssignedTickets)
        .reduce((a, b) => a < b ? a : b);
    final candidates =
        workers.where((w) => w.activeAssignedTickets == minLoad).toList();
    final selected = candidates[_roundRobinCursor % candidates.length];
    _roundRobinCursor++;

    return assignTicketToWorker(
      ticketId: ticketId,
      worker: selected,
      actorUserId: actorUserId,
      actorName: actorName,
      isAutoAssigned: true,
    );
  }

  @override
  Future<List<TicketRecord>> autoAssignAllPendingTickets({
    required String actorUserId,
    required String actorName,
  }) async {
    final pending = await listTickets(
      requesterId: actorUserId,
      requesterRole: UserRoles.jefeUdi,
      statusFilter: TicketStatuses.abierto,
    );
    final updated = <TicketRecord>[];
    for (final ticket in pending) {
      if (ticket.assignedWorkerId == null) {
        final assigned = await autoAssignTicketToLeastLoadedWorker(
          ticketId: ticket.id,
          actorUserId: actorUserId,
          actorName: actorName,
        );
        if (assigned != null) {
          updated.add(assigned);
        }
      }
    }
    return updated;
  }

  @override
  Future<TicketRecord?> assignTicketToSocialService({
    required String ticketId,
    required UserRecord socialServiceStudent,
    required String actorUserId,
    required String actorName,
  }) async {
    await _db.query(
      '''
      UPDATE tickets
      SET assigned_social_service_id = @ssId,
          assigned_social_service_name = @ssName,
          status = 'asignado_servicio',
          assigned_at = COALESCE(assigned_at, NOW()),
          updated_at = NOW()
      WHERE id = @id AND status <> 'cerrado'
      ''',
      substitutionValues: <String, Object?>{
        'id': ticketId,
        'ssId': socialServiceStudent.id,
        'ssName': socialServiceStudent.fullName,
      },
    );
    return findTicketById(ticketId);
  }

  @override
  Future<TicketRecord?> closeTicket({
    required String ticketId,
    required UserRecord closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  }) async {
    if (resolutionPhotoBase64.trim().isEmpty) {
      throw ArgumentError(
        'Para cerrar un ticket es obligatorio adjuntar la foto del trabajo terminado.',
      );
    }

    await _db.query(
      '''
      UPDATE tickets
      SET status = 'cerrado',
          resolution_photo_base64 = @photo,
          resolution_notes = @notes,
          closed_by_id = @closerId,
          closed_by_name = @closerName,
          closed_by_email = @closerEmail,
          closed_at = NOW(),
          updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': ticketId,
        'photo': resolutionPhotoBase64.trim(),
        'notes': resolutionNotes?.trim(),
        'closerId': closer.id,
        'closerName': closer.fullName,
        'closerEmail': closer.email,
      },
    );
    return findTicketById(ticketId);
  }

  @override
  Future<void> logEmail({
    required String eventType,
    required List<String> recipients,
    required String subject,
    required String deliveryStatus,
    String? ticketId,
    String? errorMessage,
  }) async {
    await _db.query(
      '''
      INSERT INTO email_logs (ticket_id, event_type, recipients, subject, delivery_status, error_message, sent_at)
      VALUES (@ticketId, @eventType, @recipients, @subject, @status, @error, NOW())
      ''',
      substitutionValues: <String, Object?>{
        'ticketId': ticketId,
        'eventType': eventType,
        'recipients': recipients.join(', '),
        'subject': subject,
        'status': deliveryStatus,
        'error': errorMessage,
      },
    );
  }

  @override
  Future<List<EmailLogRecord>> listEmailLogs() async {
    final rows = await _db.mappedResultsQuery(
      'SELECT * FROM email_logs ORDER BY sent_at DESC LIMIT 100',
    );
    return rows.map((r) {
      final map = r['email_logs'] ?? r.values.first;
      return EmailLogRecord(
        id: map['id'] as int,
        ticketId: map['ticket_id'] as String?,
        eventType: map['event_type'] as String,
        recipients: (map['recipients'] as String)
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        subject: map['subject'] as String,
        deliveryStatus: map['delivery_status'] as String,
        errorMessage: map['error_message'] as String?,
        sentAt: (map['sent_at'] as DateTime).toUtc(),
      );
    }).toList();
  }

  /// Mapea una fila SQL de `users` (incluyendo `active_count`) a [UserRecord].
  UserRecord _mapUserRow(Map<String, Map<String, dynamic>> row) {
    final u = row['users'] ?? row.values.first;
    final extra = row[''] ?? <String, dynamic>{};
    final activeRaw = extra['active_count'] ?? u['active_count'] ?? 0;
    final activeCount = activeRaw is int
        ? activeRaw
        : int.tryParse(activeRaw.toString()) ?? 0;

    return UserRecord(
      id: u['id'] as String,
      identifier: u['identifier'] as String,
      fullName: u['full_name'] as String,
      email: u['email'] as String,
      passwordHash: u['password_hash'] as String,
      role: u['role'] as String,
      avatarUrl: u['avatar_url'] as String?,
      phone: u['phone'] as String?,
      isActive: u['is_active'] as bool? ?? true,
      emailVerified: u['email_verified'] as bool? ?? true,
      isApproved: u['is_approved'] as bool? ?? true,
      verificationCode: u['verification_code'] as String?,
      verificationExpiresAt:
          (u['verification_expires_at'] as DateTime?)?.toUtc(),
      resetTokenHash: u['reset_token_hash'] as String?,
      resetTokenExpiresAt:
          (u['reset_token_expires_at'] as DateTime?)?.toUtc(),
      createdAt: (u['created_at'] as DateTime?)?.toUtc() ??
          DateTime.now().toUtc(),
      activeAssignedTickets: activeCount,
    );
  }

  /// Mapea una fila SQL de `tickets` a [TicketRecord].
  TicketRecord _mapTicketRow(Map<String, Map<String, dynamic>> row) {
    final t = row['tickets'] ?? row.values.first;
    return TicketRecord(
      id: t['id'] as String,
      folio: t['folio'] as String,
      clientTempId: t['client_temp_id'] as String?,
      type: t['type'] as String,
      status: t['status'] as String,
      title: t['title'] as String,
      description: t['description'] as String,
      laboratory: t['laboratory'] as String?,
      equipmentCode: t['equipment_code'] as String?,
      institutionalEmailRequested:
          t['institutional_email_requested'] as bool? ?? false,
      problemPhotoBase64: t['problem_photo_base64'] as String?,
      resolutionPhotoBase64: t['resolution_photo_base64'] as String?,
      resolutionNotes: t['resolution_notes'] as String?,
      createdById: t['created_by_id'] as String,
      createdByName: t['created_by_name'] as String,
      createdByEmail: t['created_by_email'] as String,
      createdByBoleta: t['created_by_boleta'] as String,
      assignedWorkerId: t['assigned_worker_id'] as String?,
      assignedWorkerName: t['assigned_worker_name'] as String?,
      assignedSocialServiceId: t['assigned_social_service_id'] as String?,
      assignedSocialServiceName: t['assigned_social_service_name'] as String?,
      closedById: t['closed_by_id'] as String?,
      closedByName: t['closed_by_name'] as String?,
      closedByEmail: t['closed_by_email'] as String?,
      helpRequested: t['help_requested'] as bool? ?? false,
      helpRequestNotes: t['help_request_notes'] as String?,
      helpRequestedByName: t['help_requested_by_name'] as String?,
      createdOffline: t['created_offline'] as bool? ?? false,
      createdAt: (t['created_at'] as DateTime).toUtc(),
      assignedAt: (t['assigned_at'] as DateTime?)?.toUtc(),
      closedAt: (t['closed_at'] as DateTime?)?.toUtc(),
      updatedAt: (t['updated_at'] as DateTime).toUtc(),
    );
  }

  @override
  Future<bool> deleteUser(String userId) async {
    final affected = await _db.execute(
      'DELETE FROM users WHERE id = @id',
      substitutionValues: <String, Object?>{'id': userId},
    );
    return affected > 0;
  }

  @override
  Future<UserRecord?> changeUserRole({
    required String targetUserId,
    required String newRole,
  }) async {
    await _db.query(
      '''
      UPDATE users
      SET role = @role, updated_at = NOW()
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': targetUserId,
        'role': newRole,
      },
    );
    return findUserById(targetUserId);
  }

  @override
  Future<List<UserRecord>> listStudentsAndSocialService({
    String? searchQuery,
  }) async {
    final q = searchQuery?.trim().toLowerCase() ?? '';
    final rows = await _db.mappedResultsQuery(
      q.isEmpty
          ? '''
            SELECT u.*,
              (SELECT COUNT(*) FROM tickets t
               WHERE (t.assigned_worker_id = u.id OR t.assigned_social_service_id = u.id)
                 AND t.status <> 'cerrado') AS active_count
            FROM users u
            WHERE u.role IN ('alumno', 'servicio_social')
              AND u.is_active = TRUE
              AND u.email_verified = TRUE
              AND u.is_approved = TRUE
            ORDER BY u.role DESC, u.full_name ASC
            '''
          : '''
            SELECT u.*,
              (SELECT COUNT(*) FROM tickets t
               WHERE (t.assigned_worker_id = u.id OR t.assigned_social_service_id = u.id)
                 AND t.status <> 'cerrado') AS active_count
            FROM users u
            WHERE u.role IN ('alumno', 'servicio_social')
              AND u.is_active = TRUE
              AND u.email_verified = TRUE
              AND u.is_approved = TRUE
              AND (LOWER(u.full_name) LIKE @q OR LOWER(u.identifier) LIKE @q OR LOWER(u.email) LIKE @q)
            ORDER BY u.role DESC, u.full_name ASC
            ''',
      substitutionValues: q.isEmpty
          ? const <String, Object?>{}
          : <String, Object?>{'q': '%$q%'},
    );
    return rows.map(_mapUserRow).toList();
  }

  @override
  Future<TicketRecord?> findActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  }) async {
    final rows = await _db.mappedResultsQuery(
      '''
      SELECT * FROM tickets
      WHERE status <> 'cerrado'
        AND LOWER(TRIM(COALESCE(laboratory, ''))) = LOWER(TRIM(@lab))
        AND LOWER(TRIM(COALESCE(equipment_code, ''))) = LOWER(TRIM(@equip))
      ORDER BY created_at DESC
      LIMIT 1
      ''',
      substitutionValues: <String, Object?>{
        'lab': laboratory,
        'equip': equipmentCode,
      },
    );
    if (rows.isEmpty) return null;
    return _mapTicketRow(rows.first);
  }

  @override
  Future<TicketRecord?> requestHelpOnTicket({
    required String ticketId,
    required UserRecord requester,
    required String notes,
  }) async {
    await _db.query(
      '''
      UPDATE tickets
      SET help_requested = TRUE,
          help_request_notes = @notes,
          help_requested_by_name = @requesterName,
          status = 'en_proceso',
          updated_at = NOW()
      WHERE id = @id AND status <> 'cerrado'
      ''',
      substitutionValues: <String, Object?>{
        'id': ticketId,
        'notes': notes.trim(),
        'requesterName': requester.fullName,
      },
    );
    return findTicketById(ticketId);
  }

  @override
  Future<SocialServiceHourRecord> recordSocialServiceHours({
    required UserRecord student,
    required UserRecord recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    final hours = SocialServiceHourRecord.calculateHours(checkIn, checkOut);
    final now = DateTime.now().toUtc();
    final id = 'hrs_${now.microsecondsSinceEpoch}';
    final checkInUtc = checkIn.toUtc();
    final checkOutUtc = checkOut.toUtc();

    await _db.query(
      '''
      INSERT INTO social_service_hours (
        id, student_id, student_name, student_boleta,
        recorded_by_id, recorded_by_name, check_in, check_out, hours,
        activity_description, work_date, created_at
      ) VALUES (
        @id, @studentId, @studentName, @studentBoleta,
        @recordedById, @recordedByName, @checkIn, @checkOut, @hours,
        @desc, @checkIn, @now
      )
      ''',
      substitutionValues: <String, Object?>{
        'id': id,
        'studentId': student.id,
        'studentName': student.fullName,
        'studentBoleta': student.identifier,
        'recordedById': recorder.id,
        'recordedByName': recorder.fullName,
        'checkIn': checkInUtc,
        'checkOut': checkOutUtc,
        'hours': hours,
        'desc': activityDescription.trim(),
        'now': now,
      },
    );
    return SocialServiceHourRecord(
      id: id,
      studentId: student.id,
      studentName: student.fullName,
      studentBoleta: student.identifier,
      recordedById: recorder.id,
      recordedByName: recorder.fullName,
      checkIn: checkInUtc,
      checkOut: checkOutUtc,
      hours: hours,
      activityDescription: activityDescription.trim(),
      workDate: checkInUtc,
    );
  }

  @override
  Future<SocialServiceHourRecord?> updateSocialServiceHourRecord({
    required String recordId,
    required DateTime checkIn,
    required DateTime checkOut,
    required String updatedByName,
    String activityDescription = '',
  }) async {
    final hours = SocialServiceHourRecord.calculateHours(checkIn, checkOut);
    final checkInUtc = checkIn.toUtc();
    final checkOutUtc = checkOut.toUtc();

    final affected = await _db.execute(
      '''
      UPDATE social_service_hours
      SET check_in = @checkIn,
          check_out = @checkOut,
          hours = @hours,
          work_date = @checkIn,
          recorded_by_name = @updatedBy,
          activity_description = @desc
      WHERE id = @id
      ''',
      substitutionValues: <String, Object?>{
        'id': recordId,
        'checkIn': checkInUtc,
        'checkOut': checkOutUtc,
        'hours': hours,
        'updatedBy': updatedByName,
        'desc': activityDescription.trim(),
      },
    );
    if (affected == 0) return null;

    final all = await listSocialServiceHours();
    for (final item in all) {
      if (item.id == recordId) return item;
    }
    return null;
  }

  @override
  Future<SocialServiceHourRecord?> deleteSocialServiceHourRecord(
    String recordId,
  ) async {
    final all = await listSocialServiceHours();
    SocialServiceHourRecord? target;
    for (final item in all) {
      if (item.id == recordId) {
        target = item;
        break;
      }
    }
    if (target == null) return null;
    await _db.execute(
      'DELETE FROM social_service_hours WHERE id = @id',
      substitutionValues: <String, Object?>{'id': recordId},
    );
    return target;
  }

  @override
  Future<List<SocialServiceHourRecord>> listSocialServiceHours({
    String? studentId,
  }) async {
    final hasFilter = studentId != null && studentId.trim().isNotEmpty;
    final rows = await _db.mappedResultsQuery(
      hasFilter
          ? 'SELECT * FROM social_service_hours WHERE student_id = @studentId ORDER BY check_in DESC'
          : 'SELECT * FROM social_service_hours ORDER BY check_in DESC',
      substitutionValues: hasFilter
          ? <String, Object?>{'studentId': studentId}
          : const <String, Object?>{},
    );
    return rows.map((r) {
      final m = r['social_service_hours'] ?? r.values.first;
      final rawHours = m['hours'];
      final parsedHours = rawHours is num
          ? rawHours.toDouble()
          : double.tryParse(rawHours.toString()) ?? 0.0;
      final workDate = (m['work_date'] as DateTime?)?.toUtc() ??
          DateTime.now().toUtc();
      final checkIn = (m['check_in'] as DateTime?)?.toUtc() ?? workDate;
      final checkOut = (m['check_out'] as DateTime?)?.toUtc() ??
          checkIn.add(Duration(minutes: (parsedHours * 60).round()));
      return SocialServiceHourRecord(
        id: m['id'] as String,
        studentId: m['student_id'] as String,
        studentName: m['student_name'] as String,
        studentBoleta: m['student_boleta'] as String,
        recordedById: m['recorded_by_id'] as String? ?? '',
        recordedByName: m['recorded_by_name'] as String,
        checkIn: checkIn,
        checkOut: checkOut,
        hours: parsedHours,
        activityDescription: m['activity_description'] as String? ?? '',
        workDate: workDate,
      );
    }).toList();
  }

  @override
  Future<double> getStudentTotalHours(String studentId) async {
    final records = await listSocialServiceHours(studentId: studentId);
    final sum = records.fold<double>(0.0, (acc, r) => acc + r.hours);
    return double.parse(sum.toStringAsFixed(2));
  }

  @override
  Future<List<LaboratorySlotOccupancyRecord>> listLaboratoryOccupancyForDate(
    String recordDate,
  ) async {
    final rows = await _db.mappedResultsQuery(
      'SELECT * FROM laboratory_hourly_occupancy WHERE record_date = @date',
      substitutionValues: <String, Object?>{'date': recordDate},
    );
    final existingMap = <String, LaboratorySlotOccupancyRecord>{};
    for (final r in rows) {
      final m = r['laboratory_hourly_occupancy'] ?? r.values.first;
      final labCode = m['lab_code'] as String;
      final slot = m['hour_slot'] as String;
      existingMap['${labCode}_$slot'] = LaboratorySlotOccupancyRecord(
        id: m['id'] as String,
        labCode: labCode,
        labName: m['lab_name'] as String,
        recordDate: m['record_date'] as String,
        hourSlot: slot,
        isOccupied: m['is_occupied'] as bool? ?? false,
        updatedByName: m['updated_by_name'] as String?,
        updatedAt: (m['updated_at'] as DateTime).toUtc(),
      );
    }

    // Rellena la matriz completa de 12 laboratorios × 9 bloques horarios marcando los no registrados como libres.
    final result = <LaboratorySlotOccupancyRecord>[];
    final now = DateTime.now().toUtc();
    for (final entry in EscomCatalog.laboratories.entries) {
      for (final slot in EscomCatalog.escomHourSlots) {
        final key = '${entry.key}_$slot';
        result.add(
          existingMap[key] ??
              LaboratorySlotOccupancyRecord(
                id: '${recordDate}_${entry.key}_$slot',
                labCode: entry.key,
                labName: entry.value,
                recordDate: recordDate,
                hourSlot: slot,
                isOccupied: false,
                updatedAt: now,
              ),
        );
      }
    }
    return result;
  }

  @override
  Future<LaboratorySlotOccupancyRecord> setLaboratorySlotOccupancy({
    required String labCode,
    required String recordDate,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
  }) async {
    final labName = EscomCatalog.laboratories[labCode];
    if (labName == null) {
      throw ArgumentError('Código de laboratorio ESCOM inválido: $labCode');
    }
    if (!EscomCatalog.escomHourSlots.contains(hourSlot)) {
      throw ArgumentError('Bloque de Hora ESCOM inválido: $hourSlot');
    }

    final id = '${recordDate}_${labCode}_$hourSlot';
    final now = DateTime.now().toUtc();
    await _db.query(
      '''
      INSERT INTO laboratory_hourly_occupancy (
        id, lab_code, lab_name, record_date, hour_slot, is_occupied, updated_by_name, updated_at
      ) VALUES (
        @id, @labCode, @labName, @recordDate, @hourSlot, @isOccupied, @updatedBy, @now
      )
      ON CONFLICT (lab_code, record_date, hour_slot) DO UPDATE
      SET is_occupied = @isOccupied,
          updated_by_name = @updatedBy,
          updated_at = @now
      ''',
      substitutionValues: <String, Object?>{
        'id': id,
        'labCode': labCode,
        'labName': labName,
        'recordDate': recordDate,
        'hourSlot': hourSlot,
        'isOccupied': isOccupied,
        'updatedBy': updatedByName,
        'now': now,
      },
    );

    return LaboratorySlotOccupancyRecord(
      id: id,
      labCode: labCode,
      labName: labName,
      recordDate: recordDate,
      hourSlot: hourSlot,
      isOccupied: isOccupied,
      updatedByName: updatedByName,
      updatedAt: now,
    );
  }
}

/// Implementación en memoria con datos semilla de [DatabaseRepository], usada para
/// pruebas unitarias y como respaldo cuando PostgreSQL no está disponible en desarrollo local.
class InMemoryDatabaseRepository implements DatabaseRepository {
  /// Crea una instancia de [InMemoryDatabaseRepository].
  InMemoryDatabaseRepository({PasswordHasher? hasher})
      : _hasher = hasher ?? const PasswordHasher(logRounds: 10);

  final PasswordHasher _hasher;
  final Map<String, UserRecord> _usersById = <String, UserRecord>{};
  final Map<String, TicketRecord> _ticketsById = <String, TicketRecord>{};
  final List<EmailLogRecord> _emailLogs = <EmailLogRecord>[];
  final List<SocialServiceHourRecord> _hoursLogs = <SocialServiceHourRecord>[];
  final Map<String, LaboratorySlotOccupancyRecord> _labOccupancyByKey =
      <String, LaboratorySlotOccupancyRecord>{};

  SystemAlertRecord _systemAlert = SystemAlertRecord(
    internetOutageActive: false,
    outageMessage:
        'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.',
    designatedHoursWorkerId: 'usr_trab_1',
    designatedHoursWorkerName: 'Ing. Carlos Méndez (Trabajador UDI)',
    updatedAt: DateTime.now().toUtc(),
  );

  int _folioCounter = 1;
  int _roundRobinCursor = 0;

  @override
  Future<void> initialize() async {
    if (_usersById.isNotEmpty) return;

    final now = DateTime.now().toUtc();
    final defaultPassHash = _hasher.hashPassword('EscomUdi2027!');

    final seedUsers = <UserRecord>[
      UserRecord(
        id: 'usr_jefe_1',
        identifier: 'EMP-UDI-001',
        fullName: 'José Fausto Romero Lujambio',
        email: 'galvandiazmarin@gmail.com',
        passwordHash: defaultPassHash,
        role: UserRoles.jefeUdi,
        phone: '5557296000 ext 52001',
        createdAt: now,
      ),
      UserRecord(
        id: 'usr_trab_1',
        identifier: 'EMP-UDI-101',
        fullName: 'Ing. Carlos Méndez (Trabajador UDI)',
        email: 'carlos.udi@escom.ipn.mx',
        passwordHash: defaultPassHash,
        role: UserRoles.trabajadorUdi,
        phone: '5557296000 ext 52011',
        createdAt: now,
      ),
      UserRecord(
        id: 'usr_trab_2',
        identifier: 'EMP-UDI-102',
        fullName: 'Ing. Laura Gómez (Trabajadora UDI)',
        email: 'laura.udi@escom.ipn.mx',
        passwordHash: defaultPassHash,
        role: UserRoles.trabajadorUdi,
        phone: '5557296000 ext 52012',
        createdAt: now,
      ),
      UserRecord(
        id: 'usr_ss_1',
        identifier: '2022630101',
        fullName: 'Diego Hernández (Servicio Social UDI)',
        email: 'dhernandez2201@alumno.ipn.mx',
        passwordHash: defaultPassHash,
        role: UserRoles.servicioSocial,
        phone: '5512345678',
        createdAt: now,
      ),
      UserRecord(
        id: 'usr_ss_2',
        identifier: '2022630102',
        fullName: 'Valeria Torres (Servicio Social UDI)',
        email: 'vtorres2202@alumno.ipn.mx',
        passwordHash: defaultPassHash,
        role: UserRoles.servicioSocial,
        phone: '5587654321',
        createdAt: now,
      ),
      UserRecord(
        id: 'usr_alum_1',
        identifier: '2024630555',
        fullName: 'Alejandro Ramírez (Alumno ESCOM)',
        email: 'aramirez2405@alumno.ipn.mx',
        passwordHash: defaultPassHash,
        role: UserRoles.alumno,
        phone: '5544332211',
        createdAt: now,
      ),
    ];

    for (final user in seedUsers) {
      _usersById[user.id] = user;
    }

    // Siembra reportes de ejemplo con nombres oficiales de laboratorios y códigos de equipo ESCOM.
    await createTicket(
      type: TicketTypes.malFuncionamiento,
      title: 'PC-08 no enciende fuente de poder en 1104',
      description:
          'La computadora PC-08 del 1104: Laboratorio de Redes no da video ni enciende el LED frontal.',
      laboratory: '1104: Laboratorio de Redes',
      equipmentCode: 'PC-08',
      creator: seedUsers.last,
    );

    await createTicket(
      type: TicketTypes.perdidaCorreo,
      title: 'Solicitud de Correo Institucional (@alumno.ipn.mx)',
      description:
          'Solicito recuperación/acceso a mi correo institucional por pérdida de credenciales y cambio de dispositivo.',
      creator: seedUsers.last,
    );

    final seedCheckIn = DateTime.utc(now.year, now.month, now.day, 14, 0);
    final seedCheckOut = DateTime.utc(now.year, now.month, now.day, 18, 0);
    _hoursLogs.add(
      SocialServiceHourRecord(
        id: 'hrs_seed_1',
        studentId: 'usr_ss_1',
        studentName: 'Diego Hernández (Servicio Social UDI)',
        studentBoleta: '2022630101',
        recordedById: 'usr_trab_1',
        recordedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
        checkIn: seedCheckIn,
        checkOut: seedCheckOut,
        hours: 4.0,
        activityDescription:
            'Soporte preventivo en 1104: Laboratorio de Redes.',
        workDate: seedCheckIn,
      ),
    );

    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await setLaboratorySlotOccupancy(
      labCode: '1104',
      recordDate: todayStr,
      hourSlot: '07:00 - 08:30',
      isOccupied: true,
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
    );
    await setLaboratorySlotOccupancy(
      labCode: '1105',
      recordDate: todayStr,
      hourSlot: '08:30 - 10:00',
      isOccupied: true,
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
    );
  }

  /// Cuenta los tickets no cerrados asignados al usuario como trabajador o servicio social.
  int _countActiveTicketsForUser(String userId) {
    return _ticketsById.values.where((t) {
      if (t.status == TicketStatuses.cerrado) return false;
      return t.assignedWorkerId == userId ||
          t.assignedSocialServiceId == userId;
    }).length;
  }

  /// Adjunta al registro de usuario el conteo actualizado de tickets activos asignados.
  UserRecord _withLiveTicketCount(UserRecord user) {
    return user.copyWith(
      activeAssignedTickets: _countActiveTicketsForUser(user.id),
    );
  }

  @override
  Future<UserRecord?> findUserByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    for (final u in _usersById.values) {
      if (u.isActive && u.email.toLowerCase() == normalized) {
        return _withLiveTicketCount(u);
      }
    }
    return null;
  }

  @override
  Future<UserRecord?> findUserById(String id) async {
    final user = _usersById[id];
    if (user == null || !user.isActive) return null;
    return _withLiveTicketCount(user);
  }

  @override
  Future<UserRecord?> findUserByIdentifier(String identifier) async {
    final normalized = identifier.trim().toLowerCase();
    for (final u in _usersById.values) {
      if (u.identifier.toLowerCase() == normalized) {
        return _withLiveTicketCount(u);
      }
    }
    return null;
  }

  @override
  Future<UserRecord> createUser({
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    String? phone,
    String? avatarUrl,
    bool emailVerified = true,
    bool isApproved = true,
    String? verificationCode,
    DateTime? verificationExpiresAt,
  }) async {
    final id =
        'usr_${_usersById.length + 1}_${DateTime.now().millisecondsSinceEpoch}';
    final user = UserRecord(
      id: id,
      identifier: identifier.trim(),
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      passwordHash: passwordHash,
      role: role,
      phone: phone,
      avatarUrl: avatarUrl,
      emailVerified: emailVerified,
      isApproved: isApproved,
      verificationCode: verificationCode,
      verificationExpiresAt: verificationExpiresAt?.toUtc(),
      createdAt: DateTime.now().toUtc(),
    );
    _usersById[id] = user;
    return user;
  }

  @override
  Future<UserRecord?> updatePendingRegistration({
    required String userId,
    required String identifier,
    required String fullName,
    required String email,
    required String passwordHash,
    required String role,
    required String verificationCode,
    required DateTime verificationExpiresAt,
    String? phone,
  }) async {
    final existing = _usersById[userId];
    if (existing == null || existing.emailVerified) return null;
    final updated = existing.copyWith(
      identifier: identifier.trim(),
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      passwordHash: passwordHash,
      role: role,
      phone: phone,
      emailVerified: false,
      isApproved: role != UserRoles.trabajadorUdi,
      verificationCode: verificationCode,
      verificationExpiresAt: verificationExpiresAt.toUtc(),
    );
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<UserRecord?> setVerificationCode({
    required String userId,
    required String verificationCode,
    required DateTime verificationExpiresAt,
  }) async {
    final existing = _usersById[userId];
    if (existing == null) return null;
    final updated = existing.copyWith(
      verificationCode: verificationCode,
      verificationExpiresAt: verificationExpiresAt.toUtc(),
    );
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<UserRecord?> markEmailVerified(String userId) async {
    final existing = _usersById[userId];
    if (existing == null) return null;
    final updated = existing.copyWith(
      emailVerified: true,
      clearVerificationCode: true,
    );
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<List<UserRecord>> listPendingWorkerApprovals() async {
    return _usersById.values
        .where(
          (u) =>
              u.isActive &&
              u.role == UserRoles.trabajadorUdi &&
              u.emailVerified &&
              !u.isApproved,
        )
        .map(_withLiveTicketCount)
        .toList();
  }

  @override
  Future<UserRecord?> approveWorker(String userId) async {
    final existing = _usersById[userId];
    if (existing == null ||
        existing.role != UserRoles.trabajadorUdi ||
        !existing.emailVerified) {
      return null;
    }
    final updated = existing.copyWith(isApproved: true);
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<void> setPasswordResetToken({
    required String userId,
    required String resetTokenHash,
    required DateTime expiresAt,
  }) async {
    final existing = _usersById[userId];
    if (existing == null) return;
    _usersById[userId] = existing.copyWith(
      resetTokenHash: resetTokenHash,
      resetTokenExpiresAt: expiresAt.toUtc(),
    );
  }

  @override
  Future<UserRecord?> completePasswordReset({
    required String userId,
    required String newPasswordHash,
  }) async {
    final existing = _usersById[userId];
    if (existing == null) return null;
    final updated = existing.copyWith(
      passwordHash: newPasswordHash,
      clearResetToken: true,
    );
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<UserRecord?> updateUserProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? avatarUrl,
    String? passwordHash,
  }) async {
    final existing = _usersById[userId];
    if (existing == null) return null;
    final updated = existing.copyWith(
      fullName: fullName?.trim().isNotEmpty == true ? fullName!.trim() : null,
      phone: phone,
      avatarUrl: avatarUrl,
      passwordHash: passwordHash,
    );
    _usersById[userId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<List<UserRecord>> listUsersByRole(String role) async {
    final list = _usersById.values
        .where(
          (u) => u.isActive && u.role == role && u.emailVerified && u.isApproved,
        )
        .map(_withLiveTicketCount)
        .toList();
    list.sort((a, b) {
      final cmp =
          a.activeAssignedTickets.compareTo(b.activeAssignedTickets);
      if (cmp != 0) return cmp;
      return a.fullName.compareTo(b.fullName);
    });
    return list;
  }

  @override
  Future<String> getPrimaryJefeEmail(String fallbackEmail) async {
    final jefes = await listUsersByRole(UserRoles.jefeUdi);
    return jefes.isNotEmpty ? jefes.first.email : fallbackEmail;
  }

  @override
  Future<SystemAlertRecord> getSystemAlert() async => _systemAlert;

  @override
  Future<SystemAlertRecord> updateSystemAlert({
    required bool internetOutageActive,
    required String outageMessage,
    required String updatedByUserId,
  }) async {
    _systemAlert = SystemAlertRecord(
      internetOutageActive: internetOutageActive,
      outageMessage: outageMessage,
      updatedBy: updatedByUserId,
      designatedHoursWorkerId: _systemAlert.designatedHoursWorkerId,
      designatedHoursWorkerName: _systemAlert.designatedHoursWorkerName,
      updatedAt: DateTime.now().toUtc(),
    );
    return _systemAlert;
  }

  @override
  Future<SystemAlertRecord> setDesignatedHoursWorker({
    required UserRecord worker,
    required String updatedByUserId,
  }) async {
    _systemAlert = SystemAlertRecord(
      internetOutageActive: _systemAlert.internetOutageActive,
      outageMessage: _systemAlert.outageMessage,
      updatedBy: updatedByUserId,
      designatedHoursWorkerId: worker.id,
      designatedHoursWorkerName: worker.fullName,
      updatedAt: DateTime.now().toUtc(),
    );
    return _systemAlert;
  }

  @override
  Future<List<TicketRecord>> listTickets({
    required String requesterId,
    required String requesterRole,
    String? statusFilter,
    String? typeFilter,
    String? searchQuery,
  }) async {
    final q = searchQuery?.trim().toLowerCase() ?? '';
    final filtered = _ticketsById.values.where((ticket) {
      if (requesterRole == UserRoles.alumno &&
          ticket.createdById != requesterId) {
        return false;
      }
      if (requesterRole == UserRoles.trabajadorUdi &&
          ticket.assignedWorkerId != requesterId) {
        return false;
      }
      if (requesterRole == UserRoles.servicioSocial &&
          ticket.assignedSocialServiceId != requesterId) {
        return false;
      }
      if (statusFilter != null &&
          statusFilter.isNotEmpty &&
          ticket.status != statusFilter) {
        return false;
      }
      if (typeFilter != null &&
          typeFilter.isNotEmpty &&
          ticket.type != typeFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = ticket.folio.toLowerCase().contains(q) ||
            ticket.title.toLowerCase().contains(q) ||
            ticket.description.toLowerCase().contains(q) ||
            ticket.createdByBoleta.toLowerCase().contains(q) ||
            (ticket.laboratory?.toLowerCase().contains(q) ?? false);
        if (!match) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return filtered;
  }

  @override
  Future<TicketRecord?> findTicketById(String ticketId) async =>
      _ticketsById[ticketId];

  @override
  Future<TicketRecord?> findTicketByClientTempId(String clientTempId) async {
    for (final t in _ticketsById.values) {
      if (t.clientTempId == clientTempId) return t;
    }
    return null;
  }

  @override
  Future<TicketRecord> createTicket({
    required String type,
    required String title,
    required String description,
    required UserRecord creator,
    String? clientTempId,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
    bool createdOffline = false,
  }) async {
    // Garantiza idempotencia en sincronización offline devolviendo el ticket existente si ya llegó clientTempId.
    if (clientTempId != null && clientTempId.isNotEmpty) {
      final existing = await findTicketByClientTempId(clientTempId);
      if (existing != null) return existing;
    }

    final now = DateTime.now().toUtc();
    final seq = (_folioCounter++).toString().padLeft(4, '0');
    final id = 'tkt_${now.microsecondsSinceEpoch}_$seq';
    final folio = 'UDI-${now.year}-$seq';

    final ticket = TicketRecord(
      id: id,
      folio: folio,
      clientTempId: clientTempId,
      type: type,
      status: TicketStatuses.abierto,
      title: title.trim(),
      description: description.trim(),
      laboratory: laboratory?.trim(),
      equipmentCode: equipmentCode?.trim(),
      institutionalEmailRequested: type == TicketTypes.perdidaCorreo,
      problemPhotoBase64: problemPhotoBase64,
      createdById: creator.id,
      createdByName: creator.fullName,
      createdByEmail: creator.email,
      createdByBoleta: creator.identifier,
      createdOffline: createdOffline,
      createdAt: now,
      updatedAt: now,
    );

    _ticketsById[id] = ticket;
    return ticket;
  }

  @override
  Future<TicketRecord?> updateTicketDetails({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    final existing = _ticketsById[ticketId];
    if (existing == null) return null;
    final updated = existing.copyWith(
      title: title.trim(),
      description: description.trim(),
      laboratory: laboratory?.trim(),
      equipmentCode: equipmentCode?.trim(),
      problemPhotoBase64: problemPhotoBase64,
      updatedAt: DateTime.now().toUtc(),
    );
    _ticketsById[ticketId] = updated;
    return updated;
  }

  @override
  Future<bool> deleteTicket(String ticketId) async {
    return _ticketsById.remove(ticketId) != null;
  }

  @override
  Future<TicketRecord?> assignTicketToWorker({
    required String ticketId,
    required UserRecord worker,
    required String actorUserId,
    required String actorName,
    bool isAutoAssigned = false,
  }) async {
    final existing = _ticketsById[ticketId];
    if (existing == null || existing.status == TicketStatuses.cerrado) {
      return null;
    }
    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      assignedWorkerId: worker.id,
      assignedWorkerName: worker.fullName,
      status: existing.status == TicketStatuses.abierto
          ? TicketStatuses.asignadoTrabajador
          : existing.status,
      assignedAt: existing.assignedAt ?? now,
      updatedAt: now,
    );
    _ticketsById[ticketId] = updated;
    return updated;
  }

  @override
  Future<TicketRecord?> autoAssignTicketToLeastLoadedWorker({
    required String ticketId,
    required String actorUserId,
    required String actorName,
  }) async {
    final workers = await listUsersByRole(UserRoles.trabajadorUdi);
    if (workers.isEmpty) return null;

    // Desempata trabajadores con la misma carga mínima usando un cursor Round-Robin.
    final minLoad = workers
        .map((w) => w.activeAssignedTickets)
        .reduce((a, b) => a < b ? a : b);
    final candidates =
        workers.where((w) => w.activeAssignedTickets == minLoad).toList();
    final chosen = candidates[_roundRobinCursor % candidates.length];
    _roundRobinCursor++;

    return assignTicketToWorker(
      ticketId: ticketId,
      worker: chosen,
      actorUserId: actorUserId,
      actorName: actorName,
      isAutoAssigned: true,
    );
  }

  @override
  Future<List<TicketRecord>> autoAssignAllPendingTickets({
    required String actorUserId,
    required String actorName,
  }) async {
    final unassigned = _ticketsById.values
        .where(
          (t) =>
              t.status == TicketStatuses.abierto && t.assignedWorkerId == null,
        )
        .toList();
    final results = <TicketRecord>[];
    for (final ticket in unassigned) {
      final assigned = await autoAssignTicketToLeastLoadedWorker(
        ticketId: ticket.id,
        actorUserId: actorUserId,
        actorName: actorName,
      );
      if (assigned != null) {
        results.add(assigned);
      }
    }
    return results;
  }

  @override
  Future<TicketRecord?> assignTicketToSocialService({
    required String ticketId,
    required UserRecord socialServiceStudent,
    required String actorUserId,
    required String actorName,
  }) async {
    final existing = _ticketsById[ticketId];
    if (existing == null || existing.status == TicketStatuses.cerrado) {
      return null;
    }
    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      assignedSocialServiceId: socialServiceStudent.id,
      assignedSocialServiceName: socialServiceStudent.fullName,
      status: TicketStatuses.asignadoServicio,
      assignedAt: existing.assignedAt ?? now,
      updatedAt: now,
    );
    _ticketsById[ticketId] = updated;
    return updated;
  }

  @override
  Future<TicketRecord?> closeTicket({
    required String ticketId,
    required UserRecord closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  }) async {
    if (resolutionPhotoBase64.trim().isEmpty) {
      throw ArgumentError(
        'Para cerrar un ticket es obligatorio adjuntar la foto del trabajo terminado.',
      );
    }
    final existing = _ticketsById[ticketId];
    if (existing == null) return null;

    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      status: TicketStatuses.cerrado,
      resolutionPhotoBase64: resolutionPhotoBase64.trim(),
      resolutionNotes: resolutionNotes?.trim() ??
          'Incidencia atendida y cerrada con evidencia fotográfica.',
      closedById: closer.id,
      closedByName: closer.fullName,
      closedByEmail: closer.email,
      closedAt: now,
      updatedAt: now,
    );
    _ticketsById[ticketId] = updated;
    return updated;
  }

  @override
  Future<void> logEmail({
    required String eventType,
    required List<String> recipients,
    required String subject,
    required String deliveryStatus,
    String? ticketId,
    String? errorMessage,
  }) async {
    _emailLogs.insert(
      0,
      EmailLogRecord(
        id: _emailLogs.length + 1,
        ticketId: ticketId,
        eventType: eventType,
        recipients: recipients,
        subject: subject,
        deliveryStatus: deliveryStatus,
        errorMessage: errorMessage,
        sentAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<List<EmailLogRecord>> listEmailLogs() async =>
      List<EmailLogRecord>.unmodifiable(_emailLogs);

  @override
  Future<bool> deleteUser(String userId) async {
    return _usersById.remove(userId) != null;
  }

  @override
  Future<UserRecord?> changeUserRole({
    required String targetUserId,
    required String newRole,
  }) async {
    final existing = _usersById[targetUserId];
    if (existing == null) return null;
    final updated = existing.copyWith(role: newRole);
    _usersById[targetUserId] = updated;
    return _withLiveTicketCount(updated);
  }

  @override
  Future<List<UserRecord>> listStudentsAndSocialService({
    String? searchQuery,
  }) async {
    final q = searchQuery?.trim().toLowerCase() ?? '';
    return _usersById.values
        .where((u) {
          if (!u.isActive || !u.emailVerified || !u.isApproved) return false;
          if (u.role != UserRoles.alumno &&
              u.role != UserRoles.servicioSocial) {
            return false;
          }
          if (q.isNotEmpty) {
            return u.fullName.toLowerCase().contains(q) ||
                u.identifier.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q);
          }
          return true;
        })
        .map(_withLiveTicketCount)
        .toList();
  }

  @override
  Future<TicketRecord?> findActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  }) async {
    final normLab = laboratory.trim().toLowerCase();
    final normEquip = equipmentCode.trim().toLowerCase();
    if (normLab.isEmpty || normEquip.isEmpty) return null;

    for (final t in _ticketsById.values) {
      if (t.status == TicketStatuses.cerrado) continue;
      if ((t.laboratory ?? '').trim().toLowerCase() == normLab &&
          (t.equipmentCode ?? '').trim().toLowerCase() == normEquip) {
        return t;
      }
    }
    return null;
  }

  @override
  Future<TicketRecord?> requestHelpOnTicket({
    required String ticketId,
    required UserRecord requester,
    required String notes,
  }) async {
    final existing = _ticketsById[ticketId];
    if (existing == null || existing.status == TicketStatuses.cerrado) {
      return null;
    }
    final updated = existing.copyWith(
      helpRequested: true,
      helpRequestNotes: notes.trim(),
      helpRequestedByName: requester.fullName,
      status: TicketStatuses.enProceso,
      updatedAt: DateTime.now().toUtc(),
    );
    _ticketsById[ticketId] = updated;
    return updated;
  }

  @override
  Future<SocialServiceHourRecord> recordSocialServiceHours({
    required UserRecord student,
    required UserRecord recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    final hours = SocialServiceHourRecord.calculateHours(checkIn, checkOut);
    final record = SocialServiceHourRecord(
      id: 'hrs_${DateTime.now().microsecondsSinceEpoch}',
      studentId: student.id,
      studentName: student.fullName,
      studentBoleta: student.identifier,
      recordedById: recorder.id,
      recordedByName: recorder.fullName,
      checkIn: checkIn.toUtc(),
      checkOut: checkOut.toUtc(),
      hours: hours,
      activityDescription: activityDescription.trim(),
      workDate: checkIn.toUtc(),
    );
    _hoursLogs.insert(0, record);
    return record;
  }

  @override
  Future<SocialServiceHourRecord?> updateSocialServiceHourRecord({
    required String recordId,
    required DateTime checkIn,
    required DateTime checkOut,
    required String updatedByName,
    String activityDescription = '',
  }) async {
    final hours = SocialServiceHourRecord.calculateHours(checkIn, checkOut);
    final idx = _hoursLogs.indexWhere((h) => h.id == recordId);
    if (idx < 0) return null;

    final old = _hoursLogs[idx];
    final updated = SocialServiceHourRecord(
      id: old.id,
      studentId: old.studentId,
      studentName: old.studentName,
      studentBoleta: old.studentBoleta,
      recordedById: old.recordedById,
      recordedByName: updatedByName,
      checkIn: checkIn.toUtc(),
      checkOut: checkOut.toUtc(),
      hours: hours,
      activityDescription: activityDescription.trim(),
      workDate: checkIn.toUtc(),
    );
    _hoursLogs[idx] = updated;
    return updated;
  }

  @override
  Future<SocialServiceHourRecord?> deleteSocialServiceHourRecord(
    String recordId,
  ) async {
    final idx = _hoursLogs.indexWhere((h) => h.id == recordId);
    if (idx < 0) return null;
    return _hoursLogs.removeAt(idx);
  }

  @override
  Future<List<SocialServiceHourRecord>> listSocialServiceHours({
    String? studentId,
  }) async {
    if (studentId != null && studentId.trim().isNotEmpty) {
      return _hoursLogs.where((h) => h.studentId == studentId).toList();
    }
    return List<SocialServiceHourRecord>.unmodifiable(_hoursLogs);
  }

  @override
  Future<double> getStudentTotalHours(String studentId) async {
    final records = await listSocialServiceHours(studentId: studentId);
    final sum = records.fold<double>(0.0, (acc, r) => acc + r.hours);
    return double.parse(sum.toStringAsFixed(2));
  }

  @override
  Future<List<LaboratorySlotOccupancyRecord>> listLaboratoryOccupancyForDate(
    String recordDate,
  ) async {
    // Rellena la matriz completa de 12 laboratorios × 9 bloques horarios marcando los no registrados como libres.
    final result = <LaboratorySlotOccupancyRecord>[];
    final now = DateTime.now().toUtc();
    for (final entry in EscomCatalog.laboratories.entries) {
      for (final slot in EscomCatalog.escomHourSlots) {
        final key = '${recordDate}_${entry.key}_$slot';
        result.add(
          _labOccupancyByKey[key] ??
              LaboratorySlotOccupancyRecord(
                id: key,
                labCode: entry.key,
                labName: entry.value,
                recordDate: recordDate,
                hourSlot: slot,
                isOccupied: false,
                updatedAt: now,
              ),
        );
      }
    }
    return result;
  }

  @override
  Future<LaboratorySlotOccupancyRecord> setLaboratorySlotOccupancy({
    required String labCode,
    required String recordDate,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
  }) async {
    final labName = EscomCatalog.laboratories[labCode];
    if (labName == null) {
      throw ArgumentError('Código de laboratorio ESCOM inválido: $labCode');
    }
    if (!EscomCatalog.escomHourSlots.contains(hourSlot)) {
      throw ArgumentError('Bloque de Hora ESCOM inválido: $hourSlot');
    }

    final key = '${recordDate}_${labCode}_$hourSlot';
    final record = LaboratorySlotOccupancyRecord(
      id: key,
      labCode: labCode,
      labName: labName,
      recordDate: recordDate,
      hourSlot: hourSlot,
      isOccupied: isOccupied,
      updatedByName: updatedByName,
      updatedAt: DateTime.now().toUtc(),
    );
    _labOccupancyByKey[key] = record;
    return record;
  }
}
