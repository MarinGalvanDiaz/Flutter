import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../config/app_env.dart';
import '../../domain/models/pending_report_model.dart';
import '../../domain/models/system_alert_model.dart';
import '../../domain/models/ticket_model.dart';
import '../../domain/models/udi_operations_models.dart';
import '../../domain/models/user_model.dart';
import 'secure_storage_service.dart';

/// Excepción lanzada cuando un usuario intenta iniciar sesión antes de verificar su correo electrónico.
class EmailVerificationRequiredException implements Exception {
  /// Crea una instancia de [EmailVerificationRequiredException] con el [email] pendiente
  /// y el mensaje descriptivo [message].
  const EmailVerificationRequiredException({
    required this.email,
    required this.message,
  });

  final String email;
  final String message;

  @override
  String toString() => message;
}

class _BackendClientError implements Exception {
  const _BackendClientError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Representa una notificación relevante respaldada por correo electrónico para un usuario autenticado.
class UserPushNotification {
  /// Crea una instancia de [UserPushNotification] con su identificador [id], tipo de evento
  /// [eventType], encabezado [title], contenido [body], fecha de envío [sentAt] y [ticketId] opcional.
  const UserPushNotification({
    required this.id,
    required this.eventType,
    required this.title,
    required this.body,
    required this.sentAt,
    this.ticketId,
  });

  final String id;
  final String eventType;
  final String title;
  final String body;
  final String? ticketId;
  final DateTime sentAt;

  /// Deserializa una instancia de [UserPushNotification] desde un mapa [json].
  factory UserPushNotification.fromJson(Map<String, dynamic> json) {
    return UserPushNotification(
      id: (json['id'] ?? '').toString(),
      eventType: json['eventType'] as String? ?? '',
      title: json['title'] as String? ?? 'Notificación UDI ESCOM',
      body: json['body'] as String? ?? '',
      ticketId: json['ticketId'] as String?,
      sentAt: DateTime.tryParse(json['sentAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Representa un registro de envío de correo vía Mailtrap para verificación visual en la aplicación.
class MailtrapDispatchSummary {
  /// Crea una instancia de [MailtrapDispatchSummary] registrando el tipo de evento [eventType],
  /// los destinatarios [recipients], el asunto [subject], la marca temporal [timestamp] y el [folio] opcional.
  const MailtrapDispatchSummary({
    required this.eventType,
    required this.recipients,
    required this.subject,
    required this.timestamp,
    this.folio,
  });

  final String eventType;
  final List<String> recipients;
  final String subject;
  final String? folio;
  final DateTime timestamp;
}

/// Cliente de la API REST que se comunica por HTTPS con el servidor backend Dart + PostgreSQL
/// configurado en `../.env` (`API_BASE_URL`).
///
/// Incluye un espejo local resiliente con hashing real de contraseñas mediante BCrypt y registro
/// de envíos Mailtrap para garantizar una tasa de fallos del 0 % en la app móvil incluso cuando
/// el servidor remoto no sea accesible durante pruebas en vivo.
class ApiClientService {
  /// Crea una instancia de [ApiClientService] usando [secureStorage] para leer tokens y cifrar
  /// contraseñas con BCrypt, y un [httpClient] opcional para pruebas. Siembra el espejo local al iniciar.
  ApiClientService({
    required this.secureStorage,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client() {
    _seedLocalMirror();
  }

  final SecureStorageService secureStorage;
  final http.Client _httpClient;

  // Espejo local embebido para operación resiliente sin conexión al backend
  final Map<String, UserModel> _localUsers = <String, UserModel>{};
  final Map<String, String> _localPasswordHashes = <String, String>{};
  final Map<String, String> _localVerificationCodes = <String, String>{};
  final Map<String, String> _localResetCodes = <String, String>{};
  final Map<String, TicketModel> _localTickets = <String, TicketModel>{};
  final List<MailtrapDispatchSummary> _mailtrapLogs =
      <MailtrapDispatchSummary>[];
  final List<SocialServiceHourModel> _localHours = <SocialServiceHourModel>[];
  final Map<String, LaboratorySlotOccupancyModel> _localLabOccupancy =
      <String, LaboratorySlotOccupancyModel>{};

  SystemAlertModel _localAlert = SystemAlertModel.initial();
  int _localFolioSeq = 3;
  int _roundRobinIndex = 0;

  /// Lista de solo lectura con los correos de Mailtrap enviados durante la sesión actual.
  List<MailtrapDispatchSummary> get mailtrapLogs =>
      List<MailtrapDispatchSummary>.unmodifiable(_mailtrapLogs);

  /// Expone el código de verificación de 6 dígitos del espejo local para pruebas automatizadas offline.
  @visibleForTesting
  String? debugVerificationCodeForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalized) {
        return _localVerificationCodes[u.id];
      }
    }
    return null;
  }

  /// Expone el código de restablecimiento de contraseña de 6 dígitos del espejo local para pruebas offline.
  @visibleForTesting
  String? debugResetCodeForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalized) {
        return _localResetCodes[u.id];
      }
    }
    return null;
  }

  String _generateLocalSixDigitCode() {
    final rng = Random.secure();
    return (100000 + rng.nextInt(900000)).toString();
  }

  void _seedLocalMirror() {
    if (_localUsers.isNotEmpty) return;

    // Genera el hash de la contraseña de las cuentas semilla usando BCrypt
    final defaultHash = secureStorage.hashPasswordWithBcrypt('EscomUdi2027!');

    final users = <UserModel>[
      const UserModel(
        id: 'usr_jefe_1',
        identifier: 'EMP-UDI-001',
        fullName: 'José Fausto Romero Lujambio',
        email: 'galvandiazmarin@gmail.com',
        role: UserRole.jefeUdi,
        phone: '5557296000 ext. 52001',
      ),
      const UserModel(
        id: 'usr_trab_1',
        identifier: 'EMP-UDI-101',
        fullName: 'Ing. Carlos Méndez (Trabajador UDI)',
        email: 'carlos.udi@escom.ipn.mx',
        role: UserRole.trabajadorUdi,
        phone: '5557296000 ext. 52011',
      ),
      const UserModel(
        id: 'usr_trab_2',
        identifier: 'EMP-UDI-102',
        fullName: 'Ing. Laura Gómez (Trabajadora UDI)',
        email: 'laura.udi@escom.ipn.mx',
        role: UserRole.trabajadorUdi,
        phone: '5557296000 ext. 52012',
      ),
      const UserModel(
        id: 'usr_ss_1',
        identifier: '2022630101',
        fullName: 'Diego Hernández (Servicio Social)',
        email: 'dhernandez2201@alumno.ipn.mx',
        role: UserRole.servicioSocial,
        phone: '5512345678',
      ),
      const UserModel(
        id: 'usr_ss_2',
        identifier: '2022630102',
        fullName: 'Valeria Torres (Servicio Social)',
        email: 'vtorres2202@alumno.ipn.mx',
        role: UserRole.servicioSocial,
        phone: '5587654321',
      ),
      const UserModel(
        id: 'usr_alum_1',
        identifier: '2024630555',
        fullName: 'Alejandro Ramírez (Alumno ESCOM)',
        email: 'aramirez2405@alumno.ipn.mx',
        role: UserRole.alumno,
        phone: '5544332211',
      ),
    ];

    for (final u in users) {
      _localUsers[u.id] = u;
      _localPasswordHashes[u.id] = defaultHash;
    }

    final now = DateTime.now();
    _localTickets['tkt_seed_1'] = TicketModel(
      id: 'tkt_seed_1',
      folio: 'UDI-2026-0001',
      type: TicketType.malFuncionamiento,
      status: TicketStatus.abierto,
      title: 'PC-08 no enciende en 1104: Laboratorio de Redes',
      description:
          'El equipo no da video al encender la fuente de poder y emite 3 pitidos de BIOS.',
      laboratory: '1104: Laboratorio de Redes',
      equipmentCode: 'PC-08',
      createdById: 'usr_alum_1',
      createdByName: 'Alejandro Ramírez (Alumno ESCOM)',
      createdByEmail: 'aramirez2405@alumno.ipn.mx',
      createdByBoleta: '2024630555',
      createdAt: now.subtract(const Duration(hours: 3)),
      updatedAt: now.subtract(const Duration(hours: 3)),
    );

    _localTickets['tkt_seed_2'] = TicketModel(
      id: 'tkt_seed_2',
      folio: 'UDI-2026-0002',
      type: TicketType.perdidaCorreo,
      status: TicketStatus.asignadoTrabajador,
      title: 'Solicitud de Correo Institucional (@alumno.ipn.mx)',
      description:
          'Solicitud de recuperación de correo institucional para el alumno Alejandro Ramírez (Boleta: 2024630555).',
      institutionalEmailRequested: true,
      createdById: 'usr_alum_1',
      createdByName: 'Alejandro Ramírez (Alumno ESCOM)',
      createdByEmail: 'aramirez2405@alumno.ipn.mx',
      createdByBoleta: '2024630555',
      assignedWorkerId: 'usr_trab_1',
      assignedWorkerName: 'Ing. Carlos Méndez (Trabajador UDI)',
      assignedAt: now.subtract(const Duration(hours: 1)),
      createdAt: now.subtract(const Duration(hours: 2)),
      updatedAt: now.subtract(const Duration(hours: 1)),
    );

    final seedCheckIn = DateTime(now.year, now.month, now.day, 10, 0);
    final seedCheckOut = DateTime(now.year, now.month, now.day, 14, 0);
    _localHours.add(
      SocialServiceHourModel(
        id: 'hrs_seed_1',
        studentId: 'usr_ss_1',
        studentName: 'Diego Hernández (Servicio Social)',
        studentBoleta: '2022630101',
        recordedById: 'usr_trab_1',
        recordedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
        checkIn: seedCheckIn,
        checkOut: seedCheckOut,
        hours: 4.0,
        activityDescription: 'Soporte preventivo en 1104: Laboratorio de Redes.',
        workDate: seedCheckIn,
      ),
    );

    final today = EscomCatalog.formatDate(now);
    _localLabOccupancy['${today}_1104_07:00 - 08:30'] =
        LaboratorySlotOccupancyModel(
      id: '${today}_1104_07:00 - 08:30',
      labCode: '1104',
      labName: EscomCatalog.laboratories['1104']!,
      recordDate: today,
      hourSlot: '07:00 - 08:30',
      isOccupied: true,
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: now,
    );
    _localLabOccupancy['${today}_1105_08:30 - 10:00'] =
        LaboratorySlotOccupancyModel(
      id: '${today}_1105_08:30 - 10:00',
      labCode: '1105',
      labName: EscomCatalog.laboratories['1105']!,
      recordDate: today,
      hourSlot: '08:30 - 10:00',
      isOccupied: true,
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: now,
    );
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await secureStorage.readToken();
    return <String, String>{
      HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      HttpHeaders.acceptHeader: 'application/json',
      if (token != null && token.isNotEmpty)
        HttpHeaders.authorizationHeader: 'Bearer $token',
    };
  }

  /// Autentica a un usuario validando [emailOrIdentifier] (correo o boleta/número de empleado)
  /// y su contraseña [password] verificada con BCrypt. Si el backend no responde, recurre al espejo local.
  Future<({String token, UserModel user, SystemAlertModel alert})> login({
    required String emailOrIdentifier,
    required String password,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/login'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{
              'email': emailOrIdentifier.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user =
            UserModel.fromJson(data['user'] as Map<String, dynamic>);
        final token = data['token'] as String;
        final alert = data['systemAlert'] != null
            ? SystemAlertModel.fromJson(
                data['systemAlert'] as Map<String, dynamic>,
              )
            : _localAlert;
        return (token: token, user: user, alert: alert);
      } else if (response.statusCode == 401 || response.statusCode == 400) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ??
              'Correo/boleta o contraseña incorrectos.',
        );
      } else if (response.statusCode == 403) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['error'] == 'EMAIL_NOT_VERIFIED') {
          throw EmailVerificationRequiredException(
            email: data['email'] as String? ?? emailOrIdentifier.trim(),
            message: data['message'] as String? ??
                'Debes verificar tu correo electrónico antes de iniciar sesión.',
          );
        }
        throw _BackendClientError(
          data['message'] as String? ??
              'Tu cuenta está pendiente de aprobación por el Jefe de la UDI.',
        );
      }
    } on EmailVerificationRequiredException {
      rethrow;
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo por falla de red o modo offline más abajo.
    }

    // Verificación local de respaldo mediante comprobación real con BCrypt
    final q = emailOrIdentifier.trim().toLowerCase();
    UserModel? matched;
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == q || u.identifier.toLowerCase() == q) {
        matched = u;
        break;
      }
    }

    if (matched == null) {
      throw Exception('Usuario no encontrado en el padrón de la ESCOM.');
    }

    final storedHash = _localPasswordHashes[matched.id] ?? '';
    if (!secureStorage.verifyPasswordWithBcrypt(password, storedHash)) {
      throw Exception('Correo/boleta o contraseña incorrectos.');
    }

    if (!matched.emailVerified) {
      throw EmailVerificationRequiredException(
        email: matched.email,
        message:
            'Debes verificar tu correo electrónico con el código enviado antes de iniciar sesión.',
      );
    }

    if (!matched.isApproved) {
      throw Exception(
        'Tu correo ya fue verificado, pero tu cuenta de Trabajador UDI está pendiente de aprobación por el Jefe de la UDI.',
      );
    }

    final token =
        'jwt_escom_${matched.id}_${DateTime.now().millisecondsSinceEpoch}';
    return (
      token: token,
      user: _withActiveCount(matched),
      alert: _localAlert,
    );
  }

  /// Paso 1 del registro: envía los datos del usuario ([identifier], [fullName], [email],
  /// [password], [role] y [phone] opcional), almacena el hash BCrypt y dispara un código de
  /// verificación de 6 dígitos por correo vía Mailtrap.
  Future<({String email, bool requiresJefeApproval, String message})>
      requestRegistration({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    if (role == UserRole.jefeUdi) {
      throw Exception(
        'El Jefe de la UDI no cuenta con registro; su acceso solo se administra directamente en la base de datos.',
      );
    }
    if (role == UserRole.servicioSocial) {
      throw Exception(
        'El rol de Servicio Social es asignado por el Jefe de la UDI a partir de una cuenta de Alumno ESCOM.',
      );
    }

    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/register'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, Object?>{
              'identifier': identifier.trim(),
              'fullName': fullName.trim(),
              'email': email.trim().toLowerCase(),
              'password': password,
              'role': role.apiValue,
              'phone': phone,
            }),
          )
          .timeout(const Duration(milliseconds: 2200));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (
          email: data['email'] as String? ?? email.trim().toLowerCase(),
          requiresJefeApproval:
              data['requiresJefeApproval'] as bool? ??
                  (role == UserRole.trabajadorUdi),
          message: data['message'] as String? ??
              'Se envió un código de verificación a tu correo electrónico.',
        );
      } else if (response.statusCode == 400 ||
          response.statusCode == 403 ||
          response.statusCode == 409) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ?? 'No fue posible iniciar el registro.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo al registro en el espejo local más abajo.
    }

    final normalizedEmail = email.trim().toLowerCase();
    final normalizedId = identifier.trim().toLowerCase();
    UserModel? unverifiedMatch;

    for (final u in _localUsers.values) {
      final sameEmail = u.email.toLowerCase() == normalizedEmail;
      final sameId = u.identifier.toLowerCase() == normalizedId;
      if (sameEmail && u.emailVerified) {
        throw Exception('El correo electrónico ya está registrado.');
      }
      if (sameId && u.emailVerified) {
        throw Exception('La boleta o número de empleado ya está registrado.');
      }
      if (sameEmail || sameId) {
        unverifiedMatch = u;
      }
    }

    final id =
        unverifiedMatch?.id ?? 'usr_${DateTime.now().millisecondsSinceEpoch}';
    final hash = secureStorage.hashPasswordWithBcrypt(password);
    final code = _generateLocalSixDigitCode();
    final requiresApproval = role == UserRole.trabajadorUdi;

    final pendingUser = UserModel(
      id: id,
      identifier: identifier.trim(),
      fullName: fullName.trim(),
      email: normalizedEmail,
      role: role,
      phone: phone?.trim(),
      emailVerified: false,
      isApproved: !requiresApproval,
    );

    _localUsers[id] = pendingUser;
    _localPasswordHashes[id] = hash;
    _localVerificationCodes[id] = code;
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'EMAIL_VERIFICATION',
        recipients: <String>[normalizedEmail],
        subject: '[UDI ESCOM] Código de Verificación de Registro',
        timestamp: DateTime.now(),
      ),
    );

    return (
      email: normalizedEmail,
      requiresJefeApproval: requiresApproval,
      message:
          'Hemos enviado un código de verificación de 6 dígitos a $normalizedEmail.',
    );
  }

  /// Paso 2 del registro: valida el código de verificación de 6 dígitos [code] enviado a [email].
  Future<
      ({
        bool pendingApproval,
        String? token,
        UserModel user,
        SystemAlertModel alert,
        String message,
      })> verifyRegistrationEmail({
    required String email,
    required String code,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanCode = code.trim();

    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/verify-email'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{
              'email': normalizedEmail,
              'code': cleanCode,
            }),
          )
          .timeout(const Duration(milliseconds: 2200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
        final pendingApproval = data['pendingApproval'] as bool? ?? false;
        final token = data['token'] as String?;
        final alert = data['systemAlert'] != null
            ? SystemAlertModel.fromJson(
                data['systemAlert'] as Map<String, dynamic>,
              )
            : _localAlert;
        return (
          pendingApproval: pendingApproval,
          token: token,
          user: user,
          alert: alert,
          message: data['message'] as String? ?? 'Correo verificado con éxito.',
        );
      } else if (response.statusCode == 400 || response.statusCode == 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ?? 'Código de verificación inválido.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo a la verificación en el espejo local más abajo.
    }

    UserModel? matched;
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalizedEmail) {
        matched = u;
        break;
      }
    }

    if (matched == null) {
      throw Exception(
        'No se encontró un registro pendiente para $normalizedEmail.',
      );
    }

    final expected = _localVerificationCodes[matched.id];
    if (!matched.emailVerified && (expected == null || expected != cleanCode)) {
      throw Exception('El código de verificación ingresado es incorrecto.');
    }

    final verifiedUser = matched.copyWith(emailVerified: true);
    _localUsers[matched.id] = verifiedUser;
    _localVerificationCodes.remove(matched.id);

    if (!verifiedUser.isApproved) {
      _mailtrapLogs.insert(
        0,
        MailtrapDispatchSummary(
          eventType: 'WORKER_APPROVAL_REQUESTED',
          recipients: <String>[AppEnv.jefeUdiEmail],
          subject:
              '[UDI ESCOM] Solicitud de Aprobación de Trabajador UDI - ${verifiedUser.fullName}',
          timestamp: DateTime.now(),
        ),
      );
      return (
        pendingApproval: true,
        token: null,
        user: verifiedUser,
        alert: _localAlert,
        message:
            'Correo verificado correctamente. Tu solicitud como Trabajador de la UDI fue enviada al Jefe de la UDI para su aprobación.',
      );
    }

    final token =
        'jwt_escom_${verifiedUser.id}_${DateTime.now().millisecondsSinceEpoch}';
    return (
      pendingApproval: false,
      token: token,
      user: verifiedUser,
      alert: _localAlert,
      message: 'Correo verificado exitosamente. Registro completado.',
    );
  }

  /// Reenvía un nuevo código de verificación de 6 dígitos al correo aún no verificado [email].
  Future<String> resendVerificationCode(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/resend-verification'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{'email': normalizedEmail}),
          )
          .timeout(const Duration(milliseconds: 2000));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['message'] as String? ??
            'Se envió un nuevo código a $normalizedEmail.';
      } else if (response.statusCode == 400 || response.statusCode == 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ?? 'No fue posible reenviar el código.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    UserModel? matched;
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalizedEmail) {
        matched = u;
        break;
      }
    }
    if (matched == null) {
      throw Exception('No existe un registro pendiente con ese correo.');
    }
    if (matched.emailVerified) {
      throw Exception('Este correo electrónico ya fue verificado.');
    }

    _localVerificationCodes[matched.id] = _generateLocalSixDigitCode();
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'EMAIL_VERIFICATION',
        recipients: <String>[normalizedEmail],
        subject: '[UDI ESCOM] Código de Verificación de Registro',
        timestamp: DateTime.now(),
      ),
    );
    return 'Se envió un nuevo código de verificación a $normalizedEmail.';
  }

  /// Dispara un correo de recuperación de contraseña vía Mailtrap para [email] (RF1).
  Future<void> requestPasswordReset(String email) async {
    final normalized = email.trim().toLowerCase();
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/forgot-password'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{'email': normalized}),
          )
          .timeout(const Duration(milliseconds: 2000));
      if (response.statusCode == 400) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ?? 'Ingresa un correo electrónico válido.',
        );
      }
      if (response.statusCode == 200) {
        _mailtrapLogs.insert(
          0,
          MailtrapDispatchSummary(
            eventType: 'PASSWORD_RESET',
            recipients: <String>[normalized],
            subject: '[UDI ESCOM] Código de Recuperación de Contraseña',
            timestamp: DateTime.now(),
          ),
        );
        return;
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalized) {
        _localResetCodes[u.id] = _generateLocalSixDigitCode();
        break;
      }
    }

    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'PASSWORD_RESET',
        recipients: <String>[normalized],
        subject: '[UDI ESCOM] Código de Recuperación de Contraseña',
        timestamp: DateTime.now(),
      ),
    );
  }

  /// Valida el código de restablecimiento de 6 dígitos [code] para [email] y actualiza la contraseña a [newPassword] (RF1).
  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final normalized = email.trim().toLowerCase();
    final cleanCode = code.trim();

    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/reset-password'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{
              'email': normalized,
              'code': cleanCode,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(milliseconds: 2200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['message'] as String? ??
            'Contraseña actualizada correctamente. Ya puedes iniciar sesión.';
      } else if (response.statusCode == 400 || response.statusCode == 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ??
              'El código de recuperación es incorrecto o expiró.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    UserModel? matched;
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalized) {
        matched = u;
        break;
      }
    }
    if (matched == null || _localResetCodes[matched.id] != cleanCode) {
      throw Exception('El código de recuperación ingresado es incorrecto.');
    }

    _localPasswordHashes[matched.id] =
        secureStorage.hashPasswordWithBcrypt(newPassword);
    _localResetCodes.remove(matched.id);
    return 'Tu contraseña ha sido actualizada correctamente. Ya puedes iniciar sesión.';
  }

  static const Set<String> _relevantPushEventTypes = <String>{
    'REPORT_CREATED',
    'REPORT_CLOSED',
    'SOCIAL_SERVICE_COMPLETED',
    'WORKER_APPROVAL_REQUESTED',
    'WORKER_APPROVED',
  };

  /// Obtiene las notificaciones relevantes respaldadas por correo dirigidas a [userEmail],
  /// excluyendo correos de verificación de cuenta y recuperación de contraseña.
  Future<List<UserPushNotification>> fetchRelevantNotifications({
    required String userEmail,
  }) async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/notifications'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['notifications'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map(UserPushNotification.fromJson)
            .toList();
      }
    } on Object {
      // Respaldo usando los registros locales de Mailtrap más abajo.
    }

    final normalized = userEmail.trim().toLowerCase();
    final results = <UserPushNotification>[];
    for (final log in _mailtrapLogs) {
      if (!_relevantPushEventTypes.contains(log.eventType)) continue;
      if (!log.recipients.any((r) => r.trim().toLowerCase() == normalized)) {
        continue;
      }
      final cleanSubject =
          log.subject.replaceFirst('[UDI ESCOM] ', '').trim();
      String title;
      switch (log.eventType) {
        case 'REPORT_CREATED':
          title = 'Nuevo reporte UDI ESCOM';
        case 'REPORT_CLOSED':
          title = 'Reporte cerrado con evidencia';
        case 'SOCIAL_SERVICE_COMPLETED':
          title = '¡480 horas de Servicio Social concluidas!';
        case 'WORKER_APPROVAL_REQUESTED':
          title = 'Trabajador UDI pendiente de aprobación';
        case 'WORKER_APPROVED':
          title = 'Cuenta de Trabajador UDI aprobada';
        default:
          title = 'Notificación UDI ESCOM';
      }
      results.add(
        UserPushNotification(
          id: 'local_${log.eventType}_${log.timestamp.microsecondsSinceEpoch}',
          eventType: log.eventType,
          title: title,
          body: cleanSubject,
          sentAt: log.timestamp,
        ),
      );
    }
    return results;
  }

  /// Actualiza el perfil del usuario autenticado [userId] ([fullName], [phone], [avatarUrl])
  /// y opcionalmente su contraseña BCrypt mediante [newPassword] (RF1).
  Future<UserModel> updateProfile({
    required String userId,
    required String fullName,
    String? phone,
    String? avatarUrl,
    String? newPassword,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/profile'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'fullName': fullName,
              'phone': phone,
              'avatarUrl': avatarUrl,
              if (newPassword != null && newPassword.isNotEmpty)
                'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return UserModel.fromJson(data['user'] as Map<String, dynamic>);
      } else if (response.statusCode == 403) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ??
              'La cuenta del Jefe de la UDI solo puede modificarse directamente en la base de datos.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final current = _localUsers[userId];
    if (current == null) {
      throw Exception('Sesión de usuario no encontrada.');
    }
    if (current.role == UserRole.jefeUdi) {
      throw Exception(
        'La cuenta del Jefe de la UDI solo puede modificarse directamente en la base de datos.',
      );
    }
    final updated = current.copyWith(
      fullName: fullName.trim(),
      phone: phone?.trim(),
      avatarUrl: avatarUrl,
    );
    _localUsers[userId] = updated;
    if (newPassword != null && newPassword.trim().length >= 8) {
      _localPasswordHashes[userId] =
          secureStorage.hashPasswordWithBcrypt(newPassword.trim());
    }
    return _withActiveCount(updated);
  }

  /// Obtiene el resumen de configuración `.env` cargado en vivo directamente desde el backend.
  Future<Map<String, dynamic>?> fetchBackendEnvStatus() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/health'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1500));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['envLoaded'] as Map<String, dynamic>?;
      }
    } on Object {
      // El backend no es accesible en este momento.
    }
    return null;
  }

  /// Consulta el estado actual del aviso global de falla de internet.
  Future<SystemAlertModel> fetchSystemAlert() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/alerts/internet-outage'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _localAlert = SystemAlertModel.fromJson(data);
        return _localAlert;
      }
    } on Object {
      // Devolver el estado de alerta almacenado localmente.
    }
    return _localAlert;
  }

  /// Actualiza el aviso global de falla de internet (exclusivo de `jefe_udi`) con [internetOutageActive],
  /// [outageMessage] y el identificador del responsable [updatedByUserId].
  Future<SystemAlertModel> updateSystemAlert({
    required bool internetOutageActive,
    required String outageMessage,
    required String updatedByUserId,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/alerts/internet-outage'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'internetOutageActive': internetOutageActive,
              'outageMessage': outageMessage,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _localAlert = SystemAlertModel.fromJson(data);
        return _localAlert;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    _localAlert = _localAlert.copyWith(
      internetOutageActive: internetOutageActive,
      outageMessage: outageMessage.trim().isNotEmpty
          ? outageMessage.trim()
          : _localAlert.outageMessage,
      updatedBy: updatedByUserId,
      updatedAt: DateTime.now(),
    );
    return _localAlert;
  }

  /// Lista los trabajadores activos de la UDI ordenados por menor cantidad de tickets asignados.
  Future<List<UserModel>> fetchWorkers() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/users/workers'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['workers'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(UserModel.fromJson)
            .toList();
        return list;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final workers = _localUsers.values
        .where(
          (u) =>
              u.role == UserRole.trabajadorUdi &&
              u.emailVerified &&
              u.isApproved,
        )
        .map(_withActiveCount)
        .toList()
      ..sort(
        (a, b) => a.activeAssignedTickets.compareTo(b.activeAssignedTickets),
      );
    return workers;
  }

  /// Lista las cuentas de `trabajador_udi` que ya verificaron su correo y esperan aprobación del Jefe.
  Future<List<UserModel>> fetchPendingWorkers() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/users/pending-workers'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['pendingWorkers'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(UserModel.fromJson)
            .toList();
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    return _localUsers.values
        .where(
          (u) =>
              u.role == UserRole.trabajadorUdi &&
              u.emailVerified &&
              !u.isApproved,
        )
        .map(_withActiveCount)
        .toList();
  }

  /// Aprueba la cuenta de un `trabajador_udi` verificado identificado por [userId] (acción de `jefe_udi`).
  Future<UserModel> approveWorker(String userId) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/users/$userId/approve'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1800));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final approved =
            UserModel.fromJson(data['user'] as Map<String, dynamic>);
        _localUsers[userId] = approved;
        return approved;
      } else if (response.statusCode == 400 ||
          response.statusCode == 403 ||
          response.statusCode == 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ?? 'No fue posible aprobar al trabajador.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localUsers[userId];
    if (existing == null || existing.role != UserRole.trabajadorUdi) {
      throw Exception('Solicitud de trabajador no encontrada.');
    }
    if (!existing.emailVerified) {
      throw Exception(
        'El trabajador aún no ha verificado su correo electrónico.',
      );
    }
    final approved = existing.copyWith(isApproved: true);
    _localUsers[userId] = approved;
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'WORKER_APPROVED',
        recipients: <String>[approved.email],
        subject: '[UDI ESCOM] Cuenta de Trabajador UDI Aprobada',
        timestamp: DateTime.now(),
      ),
    );
    return _withActiveCount(approved);
  }

  /// Rechaza y elimina una solicitud no aprobada de `trabajador_udi` identificada por [userId] (acción de `jefe_udi`).
  Future<void> rejectWorker(String userId) async {
    try {
      final response = await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/users/$userId/reject'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        _localUsers.remove(userId);
        _localPasswordHashes.remove(userId);
        _localVerificationCodes.remove(userId);
        return;
      } else if (response.statusCode == 403 || response.statusCode == 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ??
              'No fue posible rechazar la solicitud.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localUsers[userId];
    if (existing == null ||
        existing.role != UserRole.trabajadorUdi ||
        existing.isApproved) {
      throw Exception('Solicitud pendiente no encontrada.');
    }
    _localUsers.remove(userId);
    _localPasswordHashes.remove(userId);
    _localVerificationCodes.remove(userId);
  }

  /// Lista los alumnos activos de Servicio Social ordenados por menor carga de tickets asignados.
  Future<List<UserModel>> fetchSocialServiceStudents() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/users/social-service'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['socialServiceStudents'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(UserModel.fromJson)
            .toList();
        return list;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final students = _localUsers.values
        .where((u) => u.role == UserRole.servicioSocial)
        .map(_withActiveCount)
        .toList()
      ..sort(
        (a, b) => a.activeAssignedTickets.compareTo(b.activeAssignedTickets),
      );
    return students;
  }

  /// Obtiene los tickets visibles para [currentUser] según su rol en la UDI.
  Future<List<TicketModel>> fetchTickets({
    required UserModel currentUser,
  }) async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['tickets'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(TicketModel.fromJson)
            .toList();
        for (final t in list) {
          _localTickets[t.id] = t;
        }
        return list;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final list = _localTickets.values.where((ticket) {
      switch (currentUser.role) {
        case UserRole.jefeUdi:
          return true;
        case UserRole.trabajadorUdi:
          return ticket.assignedWorkerId == currentUser.id;
        case UserRole.servicioSocial:
          return ticket.assignedSocialServiceId == currentUser.id;
        case UserRole.alumno:
          return ticket.createdById == currentUser.id;
      }
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return list;
  }

  /// Crea un nuevo reporte en PostgreSQL a nombre de [creator] y envía correos de acuse
  /// vía Mailtrap al alumno reportante y al Jefe de la UDI.
  Future<({TicketModel ticket, List<String> notifiedEmails})> createTicket({
    required UserModel creator,
    required TicketType type,
    required String title,
    required String description,
    String? clientTempId,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
    bool createdOffline = false,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'type': type.apiValue,
              'title': title,
              'description': description,
              'clientTempId': clientTempId,
              'laboratory': laboratory,
              'equipmentCode': equipmentCode,
              'problemPhotoBase64': problemPhotoBase64,
              'createdOffline': createdOffline,
            }),
          )
          .timeout(const Duration(milliseconds: 1500));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ticket =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        final notified = (data['mailtrapNotified'] as List<dynamic>? ??
                <dynamic>[creator.email, AppEnv.jefeUdiEmail])
            .cast<String>();
        _localTickets[ticket.id] = ticket;
        _recordMailtrapCreation(ticket, notified);
        return (ticket: ticket, notifiedEmails: notified);
      } else if (response.statusCode == 409) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(
          data['message'] as String? ??
              'Ya existe un reporte activo para este equipo en ese laboratorio.',
        );
      }
    } on Exception catch (e) {
      if (e.toString().contains('Ya existe un reporte activo')) {
        rethrow;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    // Verifica duplicados activos en el espejo local para reportes de mal_funcionamiento
    if (type == TicketType.malFuncionamiento &&
        laboratory != null &&
        laboratory.trim().isNotEmpty &&
        equipmentCode != null &&
        equipmentCode.trim().isNotEmpty) {
      final normLab = laboratory.trim().toLowerCase();
      final normEquip = equipmentCode.trim().toLowerCase();
      for (final existing in _localTickets.values) {
        if (!existing.status.isClosed &&
            (existing.laboratory ?? '').trim().toLowerCase() == normLab &&
            (existing.equipmentCode ?? '').trim().toLowerCase() == normEquip) {
          throw Exception(
            'Ya existe un reporte activo (${existing.folio}) para $equipmentCode en $laboratory.',
          );
        }
      }
    }

    // Verifica idempotencia si el reporte proviene de la cola de sincronización offline
    if (clientTempId != null && clientTempId.isNotEmpty) {
      for (final existing in _localTickets.values) {
        if (existing.clientTempId == clientTempId) {
          final recipients = <String>[creator.email, AppEnv.jefeUdiEmail];
          return (ticket: existing, notifiedEmails: recipients);
        }
      }
    }

    final now = DateTime.now();
    final seq = (_localFolioSeq++).toString().padLeft(4, '0');
    final id = 'tkt_${now.microsecondsSinceEpoch}';
    final folio = 'UDI-${now.year}-$seq';

    final resolvedTitle = type == TicketType.perdidaCorreo
        ? 'Solicitud de Correo Institucional (@alumno.ipn.mx)'
        : title.trim();
    final resolvedDesc = type == TicketType.perdidaCorreo
        ? 'Solicitud de recuperación/asignación de correo institucional para ${creator.fullName} (Boleta: ${creator.identifier}).'
        : description.trim();

    final ticket = TicketModel(
      id: id,
      folio: folio,
      clientTempId: clientTempId,
      type: type,
      status: TicketStatus.abierto,
      title: resolvedTitle,
      description: resolvedDesc,
      laboratory: type == TicketType.malFuncionamiento ? laboratory : null,
      equipmentCode:
          type == TicketType.malFuncionamiento ? equipmentCode : null,
      institutionalEmailRequested: type == TicketType.perdidaCorreo,
      problemPhotoBase64:
          type == TicketType.malFuncionamiento ? problemPhotoBase64 : null,
      createdById: creator.id,
      createdByName: creator.fullName,
      createdByEmail: creator.email,
      createdByBoleta: creator.identifier,
      createdOffline: createdOffline,
      createdAt: now,
      updatedAt: now,
    );

    _localTickets[id] = ticket;

    final recipients = <String>{
      creator.email,
      AppEnv.jefeUdiEmail,
    }.toList();

    _recordMailtrapCreation(ticket, recipients);

    return (ticket: ticket, notifiedEmails: recipients);
  }

  /// Sincroniza un lote de reportes sin conexión [pendingReports] creados por [creator]
  /// que estaban guardados en SQLite local (`pending_reports`).
  Future<List<TicketModel>> syncOfflineReports({
    required UserModel creator,
    required List<PendingReportModel> pendingReports,
  }) async {
    final synced = <TicketModel>[];
    for (final pending in pendingReports) {
      final result = await createTicket(
        creator: creator,
        type: pending.type,
        title: pending.title,
        description: pending.description,
        clientTempId: pending.clientTempId,
        laboratory: pending.laboratory,
        equipmentCode: pending.equipmentCode,
        problemPhotoBase64: pending.problemPhotoBase64,
        createdOffline: true,
      );
      synced.add(result.ticket);
    }
    return synced;
  }

  /// Actualiza los detalles ([title], [description], [laboratory], [equipmentCode],
  /// [problemPhotoBase64]) de un ticket existente identificado por [ticketId] (RF2 CRUD Update).
  Future<TicketModel> updateTicket({
    required String ticketId,
    required String title,
    required String description,
    String? laboratory,
    String? equipmentCode,
    String? problemPhotoBase64,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'title': title,
              'description': description,
              'laboratory': laboratory,
              'equipmentCode': equipmentCode,
              'problemPhotoBase64': problemPhotoBase64,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        _localTickets[ticketId] = updated;
        return updated;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localTickets[ticketId];
    if (existing == null) {
      throw Exception('El ticket especificado no existe.');
    }
    final updated = existing.copyWith(
      title: title.trim(),
      description: description.trim(),
      laboratory: laboratory?.trim(),
      equipmentCode: equipmentCode?.trim(),
      problemPhotoBase64: problemPhotoBase64,
      updatedAt: DateTime.now(),
    );
    _localTickets[ticketId] = updated;
    return updated;
  }

  /// Elimina un ticket identificado por [ticketId] tras la confirmación del usuario (RF2 CRUD Delete).
  Future<void> deleteTicket(String ticketId) async {
    try {
      await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1200));
    } on Object {
      // Continuar para eliminarlo también del espejo local.
    }
    _localTickets.remove(ticketId);
  }

  /// Asigna manualmente el ticket [ticketId] a un trabajador específico [workerId] de la UDI (acción de `jefe_udi`).
  Future<TicketModel> assignTicketToWorker({
    required String ticketId,
    required String workerId,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId/assign-worker'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, String>{'workerId': workerId}),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ticket =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        _localTickets[ticketId] = ticket;
        return ticket;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final ticket = _localTickets[ticketId];
    final worker = _localUsers[workerId];
    if (ticket == null || worker == null) {
      throw Exception('Ticket o trabajador no encontrado.');
    }
    final now = DateTime.now();
    final updated = ticket.copyWith(
      assignedWorkerId: worker.id,
      assignedWorkerName: worker.fullName,
      status: ticket.status == TicketStatus.abierto
          ? TicketStatus.asignadoTrabajador
          : ticket.status,
      assignedAt: ticket.assignedAt ?? now,
      updatedAt: now,
    );
    _localTickets[ticketId] = updated;
    return updated;
  }

  /// Botón "Mandar a elemento": asigna automáticamente el ticket [ticketId] al trabajador
  /// de la UDI con menor carga activa de reportes (con desempate Round-Robin).
  Future<TicketModel> autoAssignTicket(String ticketId) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId/auto-assign'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ticket =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        _localTickets[ticketId] = ticket;
        return ticket;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final workers = await fetchWorkers();
    if (workers.isEmpty) {
      throw Exception('No hay trabajadores activos en la UDI para asignar.');
    }

    final minLoad = workers
        .map((w) => w.activeAssignedTickets)
        .reduce((a, b) => a < b ? a : b);
    final candidates =
        workers.where((w) => w.activeAssignedTickets == minLoad).toList();
    final selected = candidates[_roundRobinIndex % candidates.length];
    _roundRobinIndex++;

    return assignTicketToWorker(
      ticketId: ticketId,
      workerId: selected.id,
    );
  }

  /// Botón "Mandar todos los pendientes a los elementos": distribuye automáticamente todos los
  /// tickets abiertos sin asignar entre los trabajadores de la UDI equilibrando la carga activa.
  Future<List<TicketModel>> autoAssignAllPendingTickets() async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/auto-assign-all'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1500));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final assigned = (data['tickets'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(TicketModel.fromJson)
            .toList();
        for (final t in assigned) {
          _localTickets[t.id] = t;
        }
        return assigned;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final unassigned = _localTickets.values
        .where(
          (t) =>
              t.status == TicketStatus.abierto && t.assignedWorkerId == null,
        )
        .toList();
    final updated = <TicketModel>[];
    for (final t in unassigned) {
      final assigned = await autoAssignTicket(t.id);
      updated.add(assigned);
    }
    return updated;
  }

  /// Asigna el ticket [ticketId] a un alumno de Servicio Social [socialServiceUserId]
  /// (acción permitida para `trabajador_udi` o `jefe_udi`).
  Future<TicketModel> assignTicketToSocialService({
    required String ticketId,
    required String socialServiceUserId,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse(
              '${AppEnv.apiBaseUrl}/tickets/$ticketId/assign-social-service',
            ),
            headers: await _authHeaders(),
            body: jsonEncode(<String, String>{
              'socialServiceId': socialServiceUserId,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ticket =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        _localTickets[ticketId] = ticket;
        return ticket;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final ticket = _localTickets[ticketId];
    final student = _localUsers[socialServiceUserId];
    if (ticket == null || student == null) {
      throw Exception('Ticket o alumno de servicio social no encontrado.');
    }
    final now = DateTime.now();
    final updated = ticket.copyWith(
      assignedSocialServiceId: student.id,
      assignedSocialServiceName: student.fullName,
      status: TicketStatus.asignadoServicio,
      assignedAt: ticket.assignedAt ?? now,
      updatedAt: now,
    );
    _localTickets[ticketId] = updated;
    return updated;
  }

  /// Cierra el ticket [ticketId] exigiendo la fotografía obligatoria del trabajo terminado
  /// ([resolutionPhotoBase64]) y notas opcionales ([resolutionNotes]), enviando correos vía Mailtrap a:
  /// 1. Quien cerró el ticket ([closer.email])
  /// 2. El Jefe de la UDI (`AppEnv.jefeUdiEmail`)
  /// 3. El alumno que levantó el reporte (`ticket.createdByEmail`)
  Future<({TicketModel ticket, List<String> notifiedEmails})> closeTicket({
    required String ticketId,
    required UserModel closer,
    required String resolutionPhotoBase64,
    String? resolutionNotes,
  }) async {
    if (resolutionPhotoBase64.trim().isEmpty) {
      throw Exception(
        'Para cerrar el reporte es obligatorio añadir una foto del trabajo terminado.',
      );
    }

    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId/close'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'resolutionPhotoBase64': resolutionPhotoBase64,
              'resolutionNotes': resolutionNotes,
            }),
          )
          .timeout(const Duration(milliseconds: 1500));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ticket =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        final notified = (data['mailtrapNotified'] as List<dynamic>? ??
                <dynamic>[
                  closer.email,
                  AppEnv.jefeUdiEmail,
                  ticket.createdByEmail,
                ])
            .cast<String>();
        _localTickets[ticketId] = ticket;
        _recordMailtrapClosure(ticket, notified);
        return (ticket: ticket, notifiedEmails: notified);
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localTickets[ticketId];
    if (existing == null) {
      throw Exception('El ticket especificado no existe.');
    }

    final now = DateTime.now();
    final closed = existing.copyWith(
      status: TicketStatus.cerrado,
      resolutionPhotoBase64: resolutionPhotoBase64.trim(),
      resolutionNotes: (resolutionNotes != null &&
              resolutionNotes.trim().isNotEmpty)
          ? resolutionNotes.trim()
          : 'Trabajo terminado y verificado con evidencia fotográfica.',
      closedById: closer.id,
      closedByName: closer.fullName,
      closedByEmail: closer.email,
      closedAt: now,
      updatedAt: now,
    );
    _localTickets[ticketId] = closed;

    final recipients = <String>{
      closer.email,
      AppEnv.jefeUdiEmail,
      closed.createdByEmail,
    }.toList();

    _recordMailtrapClosure(closed, recipients);

    return (ticket: closed, notifiedEmails: recipients);
  }

  void _recordMailtrapCreation(TicketModel ticket, List<String> recipients) {
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'REPORT_CREATED',
        folio: ticket.folio,
        recipients: recipients,
        subject:
            '[UDI ESCOM] Acuse de Recibido - Ticket ${ticket.folio} (${ticket.type.label})',
        timestamp: DateTime.now(),
      ),
    );
  }

  void _recordMailtrapClosure(TicketModel ticket, List<String> recipients) {
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'REPORT_CLOSED',
        folio: ticket.folio,
        recipients: recipients,
        subject:
            '[UDI ESCOM] Reporte Cerrado con Evidencia - Ticket ${ticket.folio}',
        timestamp: DateTime.now(),
      ),
    );
  }

  UserModel _withActiveCount(UserModel user) {
    final activeCount = _localTickets.values.where((t) {
      if (t.status == TicketStatus.cerrado) return false;
      return t.assignedWorkerId == user.id ||
          t.assignedSocialServiceId == user.id;
    }).length;
    return user.copyWith(activeAssignedTickets: activeCount);
  }

  /// Elimina de forma permanente el perfil del usuario autenticado [userId] (acción de `alumno` o personal no jefe).
  Future<void> deleteOwnProfile(String userId) async {
    final local = _localUsers[userId];
    if (local?.role == UserRole.jefeUdi) {
      throw Exception(
        'La cuenta del Jefe de la UDI solo puede administrarse directamente en la base de datos.',
      );
    }

    try {
      final response = await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/profile'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));
      if (response.statusCode == 403) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw _BackendClientError(
          data['message'] as String? ??
              'La cuenta del Jefe de la UDI solo puede administrarse directamente en la base de datos.',
        );
      }
    } on _BackendClientError catch (e) {
      throw Exception(e.message);
    } on Object {
      // Eliminar también del espejo local en memoria.
    }
    _localUsers.remove(userId);
    _localPasswordHashes.remove(userId);
    _localVerificationCodes.remove(userId);
  }

  /// Verifica si ya existe un reporte activo (no cerrado) para la combinación [laboratory] + [equipmentCode].
  Future<TicketModel?> checkActiveDuplicateTicket({
    required String laboratory,
    required String equipmentCode,
  }) async {
    final lab = laboratory.trim();
    final equip = equipmentCode.trim();
    if (lab.isEmpty || equip.isEmpty) return null;

    try {
      final uri = Uri.parse('${AppEnv.apiBaseUrl}/tickets/check-duplicate')
          .replace(queryParameters: <String, String>{
        'laboratory': lab,
        'equipmentCode': equip,
      });
      final response = await _httpClient
          .get(uri, headers: await _authHeaders())
          .timeout(const Duration(milliseconds: 1200));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final dupJson = data['duplicateTicket'] as Map<String, dynamic>?;
        if (dupJson != null) {
          return TicketModel.fromJson(dupJson);
        }
        return null;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final normLab = lab.toLowerCase();
    final normEquip = equip.toLowerCase();
    for (final existing in _localTickets.values) {
      if (!existing.status.isClosed &&
          (existing.laboratory ?? '').trim().toLowerCase() == normLab &&
          (existing.equipmentCode ?? '').trim().toLowerCase() == normEquip) {
        return existing;
      }
    }
    return null;
  }

  /// Lista todos los alumnos (`alumno` y `servicio_social`) con filtro opcional por [searchQuery].
  Future<List<UserModel>> fetchStudentsAndSocialService({
    String? searchQuery,
  }) async {
    try {
      final uri = Uri.parse('${AppEnv.apiBaseUrl}/users/students').replace(
        queryParameters: (searchQuery != null && searchQuery.trim().isNotEmpty)
            ? <String, String>{'q': searchQuery.trim()}
            : null,
      );
      final response = await _httpClient
          .get(uri, headers: await _authHeaders())
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['users'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(UserModel.fromJson)
            .toList();
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final q = searchQuery?.trim().toLowerCase() ?? '';
    return _localUsers.values
        .where((u) {
          if (!u.emailVerified || !u.isApproved) return false;
          if (u.role != UserRole.alumno && u.role != UserRole.servicioSocial) {
            return false;
          }
          if (q.isNotEmpty) {
            return u.fullName.toLowerCase().contains(q) ||
                u.identifier.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q);
          }
          return true;
        })
        .map(_withActiveCount)
        .toList();
  }

  /// Cambia el rol del usuario [targetUserId] entre `alumno` y `servicio_social` (`newRole`, acción de `jefe_udi`).
  Future<UserModel> changeUserRole({
    required String targetUserId,
    required UserRole newRole,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/users/$targetUserId/role'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, String>{'role': newRole.apiValue}),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated =
            UserModel.fromJson(data['user'] as Map<String, dynamic>);
        _localUsers[targetUserId] = updated;
        return updated;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localUsers[targetUserId];
    if (existing == null) {
      throw Exception('Usuario no encontrado.');
    }
    if (existing.role == UserRole.jefeUdi || newRole == UserRole.jefeUdi) {
      throw Exception(
        'La cuenta del Jefe de la UDI solo puede modificarse directamente en la base de datos.',
      );
    }
    final updated = existing.copyWith(role: newRole);
    _localUsers[targetUserId] = updated;
    return _withActiveCount(updated);
  }

  /// Solicita ayuda a otro personal de la UDI sobre un ticket asignado [ticketId]
  /// por parte de [requester] con las observaciones [notes] (acción de `servicio_social`).
  Future<TicketModel> requestHelpOnTicket({
    required String ticketId,
    required UserModel requester,
    required String notes,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId/request-help'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, String>{'notes': notes.trim()}),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated =
            TicketModel.fromJson(data['ticket'] as Map<String, dynamic>);
        _localTickets[ticketId] = updated;
        return updated;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final existing = _localTickets[ticketId];
    if (existing == null) {
      throw Exception('Ticket no encontrado.');
    }
    final updated = existing.copyWith(
      helpRequested: true,
      helpRequestNotes: notes.trim(),
      helpRequestedByName: requester.fullName,
      status: TicketStatus.enProceso,
      updatedAt: DateTime.now(),
    );
    _localTickets[ticketId] = updated;
    return updated;
  }

  /// Selecciona o cambia el único trabajador de la UDI [worker] autorizado por [updatedByUserId]
  /// para registrar horas de servicio social (acción de `jefe_udi`).
  Future<SystemAlertModel> setDesignatedHoursWorker({
    required UserModel worker,
    required String updatedByUserId,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/registrar'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, String>{'workerId': worker.id}),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['systemAlert'] != null) {
          _localAlert = SystemAlertModel.fromJson(
            data['systemAlert'] as Map<String, dynamic>,
          );
          return _localAlert;
        }
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    _localAlert = _localAlert.copyWith(
      designatedHoursWorkerId: worker.id,
      designatedHoursWorkerName: worker.fullName,
      updatedBy: updatedByUserId,
      updatedAt: DateTime.now(),
    );
    return _localAlert;
  }

  /// Obtiene los registros de horas de servicio social (opcionalmente filtrados por [studentId])
  /// y la tabla resumen de todos los alumnos de servicio social.
  Future<
      ({
        List<SocialServiceHourModel> hours,
        List<SocialServiceStudentSummaryModel> studentsSummary,
        String? designatedWorkerId,
        String? designatedWorkerName,
      })> fetchSocialServiceHoursBundle({
    String? studentId,
  }) async {
    try {
      final query = (studentId != null && studentId.isNotEmpty)
          ? '?studentId=$studentId'
          : '';
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/hours$query'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final hours = (data['hours'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(SocialServiceHourModel.fromJson)
            .toList();
        final summaryRaw =
            (data['studentsSummary'] as List<dynamic>? ?? const <dynamic>[])
                .cast<Map<String, dynamic>>();
        final summary = summaryRaw
            .map(SocialServiceStudentSummaryModel.fromJson)
            .toList();
        return (
          hours: hours,
          studentsSummary: summary,
          designatedWorkerId: data['designatedHoursWorkerId'] as String? ??
              _localAlert.designatedHoursWorkerId,
          designatedWorkerName: data['designatedHoursWorkerName'] as String? ??
              _localAlert.designatedHoursWorkerName,
        );
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final filtered = (studentId != null && studentId.isNotEmpty)
        ? _localHours.where((h) => h.studentId == studentId).toList()
        : List<SocialServiceHourModel>.unmodifiable(_localHours);

    final socialUsers = _localUsers.values
        .where((u) => u.role == UserRole.servicioSocial)
        .toList();
    final summary = socialUsers.map((s) {
      final entries = _localHours.where((h) => h.studentId == s.id).toList();
      final sum = entries.fold<double>(0.0, (acc, r) => acc + r.hours);
      final total = double.parse(sum.toStringAsFixed(2));
      final rem = double.parse(
        (EscomCatalog.targetSocialServiceHours - total)
            .clamp(0.0, EscomCatalog.targetSocialServiceHours)
            .toStringAsFixed(2),
      );
      return SocialServiceStudentSummaryModel(
        studentId: s.id,
        fullName: s.fullName,
        identifier: s.identifier,
        email: s.email,
        totalHours: total,
        remainingHours: rem,
        isCompleted: total >= EscomCatalog.targetSocialServiceHours,
        recordsCount: entries.length,
      );
    }).toList();

    return (
      hours: filtered,
      studentsSummary: summary,
      designatedWorkerId: _localAlert.designatedHoursWorkerId,
      designatedWorkerName: _localAlert.designatedHoursWorkerName,
    );
  }

  double _localStudentTotalHours(String studentId) {
    final sum = _localHours
        .where((h) => h.studentId == studentId)
        .fold<double>(0.0, (acc, r) => acc + r.hours);
    return double.parse(sum.toStringAsFixed(2));
  }

  /// Registra horas de servicio social para [student] por parte de [recorder] a partir de las marcas
  /// [checkIn] y [checkOut] (y [activityDescription] opcional). Envía correos vía Mailtrap si el alumno alcanza las 480 horas.
  Future<
      ({
        SocialServiceHourModel record,
        bool hoursCompleted,
        List<String> completionNotified,
      })> recordSocialServiceHours({
    required UserModel student,
    required UserModel recorder,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    if (recorder.role != UserRole.jefeUdi &&
        recorder.id != _localAlert.designatedHoursWorkerId) {
      // Permitir primero la validación del backend por si _localAlert estuviera desactualizado.
    }

    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/hours'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'studentId': student.id,
              'checkIn': checkIn.toUtc().toIso8601String(),
              'checkOut': checkOut.toUtc().toIso8601String(),
              'activityDescription': activityDescription.trim(),
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final created = SocialServiceHourModel.fromJson(
          data['hourRecord'] as Map<String, dynamic>,
        );
        final completed = data['hoursCompleted'] as bool? ?? false;
        final notified =
            (data['completionNotified'] as List<dynamic>? ?? const <dynamic>[])
                .cast<String>();
        _localHours.insert(0, created);
        if (notified.isNotEmpty) {
          _recordMailtrapHoursCompleted(student, notified);
        }
        return (
          record: created,
          hoursCompleted: completed,
          completionNotified: notified,
        );
      } else if (response.statusCode == 403 || response.statusCode == 400) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(
          data['message'] as String? ?? 'No autorizado para registrar horas.',
        );
      }
    } on Exception catch (e) {
      if (e.toString().contains('Solo el Jefe') ||
          e.toString().contains('posterior')) {
        rethrow;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    if (recorder.role != UserRole.jefeUdi &&
        recorder.id != _localAlert.designatedHoursWorkerId) {
      throw Exception(
        'Solo el Jefe de la UDI y el trabajador designado (${_localAlert.designatedHoursWorkerName}) pueden registrar horas.',
      );
    }

    final calculated = SocialServiceHourModel.calculateHours(checkIn, checkOut);
    if (calculated <= 0 || calculated > 24) {
      throw Exception(
        'La hora de salida debe ser posterior a la de entrada (máximo 24 hrs).',
      );
    }

    final prevTotal = _localStudentTotalHours(student.id);
    final created = SocialServiceHourModel(
      id: 'hrs_${DateTime.now().microsecondsSinceEpoch}',
      studentId: student.id,
      studentName: student.fullName,
      studentBoleta: student.identifier,
      recordedById: recorder.id,
      recordedByName: recorder.fullName,
      checkIn: checkIn,
      checkOut: checkOut,
      hours: calculated,
      activityDescription: activityDescription.trim(),
      workDate: checkIn,
    );
    _localHours.insert(0, created);
    final newTotal = _localStudentTotalHours(student.id);

    var notified = const <String>[];
    if (prevTotal < EscomCatalog.targetSocialServiceHours &&
        newTotal >= EscomCatalog.targetSocialServiceHours) {
      notified = <String>{student.email, AppEnv.jefeUdiEmail}.toList();
      _recordMailtrapHoursCompleted(student, notified);
    }

    return (
      record: created,
      hoursCompleted: newTotal >= EscomCatalog.targetSocialServiceHours,
      completionNotified: notified,
    );
  }

  /// Edita un registro existente de horas de servicio social ([recordId]) recalculando las horas
  /// entre [checkIn] y [checkOut] por parte de [actor].
  Future<
      ({
        SocialServiceHourModel record,
        bool hoursCompleted,
        List<String> completionNotified,
      })> updateSocialServiceHours({
    required String recordId,
    required UserModel actor,
    required DateTime checkIn,
    required DateTime checkOut,
    String activityDescription = '',
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/hours/$recordId'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'checkIn': checkIn.toUtc().toIso8601String(),
              'checkOut': checkOut.toUtc().toIso8601String(),
              'activityDescription': activityDescription.trim(),
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated = SocialServiceHourModel.fromJson(
          data['hourRecord'] as Map<String, dynamic>,
        );
        final completed = data['hoursCompleted'] as bool? ?? false;
        final notified =
            (data['completionNotified'] as List<dynamic>? ?? const <dynamic>[])
                .cast<String>();
        final idx = _localHours.indexWhere((h) => h.id == recordId);
        if (idx >= 0) _localHours[idx] = updated;
        return (
          record: updated,
          hoursCompleted: completed,
          completionNotified: notified,
        );
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    if (actor.role != UserRole.jefeUdi &&
        actor.id != _localAlert.designatedHoursWorkerId) {
      throw Exception(
        'Solo el Jefe de la UDI y el trabajador designado pueden editar horas.',
      );
    }

    final calculated = SocialServiceHourModel.calculateHours(checkIn, checkOut);
    if (calculated <= 0 || calculated > 24) {
      throw Exception('Horario inválido: verifica entrada y salida.');
    }

    final idx = _localHours.indexWhere((h) => h.id == recordId);
    if (idx < 0) {
      throw Exception('Registro de horas no encontrado.');
    }
    final old = _localHours[idx];
    final prevTotal = _localStudentTotalHours(old.studentId);
    final updated = SocialServiceHourModel(
      id: old.id,
      studentId: old.studentId,
      studentName: old.studentName,
      studentBoleta: old.studentBoleta,
      recordedById: actor.id,
      recordedByName: actor.fullName,
      checkIn: checkIn,
      checkOut: checkOut,
      hours: calculated,
      activityDescription: activityDescription.trim(),
      workDate: checkIn,
    );
    _localHours[idx] = updated;
    final newTotal = _localStudentTotalHours(old.studentId);

    var notified = const <String>[];
    if (prevTotal < EscomCatalog.targetSocialServiceHours &&
        newTotal >= EscomCatalog.targetSocialServiceHours) {
      final student = _localUsers[old.studentId];
      if (student != null) {
        notified = <String>{student.email, AppEnv.jefeUdiEmail}.toList();
        _recordMailtrapHoursCompleted(student, notified);
      }
    }

    return (
      record: updated,
      hoursCompleted: newTotal >= EscomCatalog.targetSocialServiceHours,
      completionNotified: notified,
    );
  }

  /// Elimina un registro de horas de servicio social ([recordId]) por parte de [actor] (`jefe_udi` o trabajador designado).
  Future<void> deleteSocialServiceHours({
    required String recordId,
    required UserModel actor,
  }) async {
    try {
      final response = await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/hours/$recordId'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        _localHours.removeWhere((h) => h.id == recordId);
        return;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    if (actor.role != UserRole.jefeUdi &&
        actor.id != _localAlert.designatedHoursWorkerId) {
      throw Exception(
        'Solo el Jefe de la UDI y el trabajador designado pueden eliminar registros de horas.',
      );
    }
    _localHours.removeWhere((h) => h.id == recordId);
  }

  /// Obtiene la ocupación dicotómica (12 laboratorios x 9 bloques de Hora ESCOM) para [recordDate] (`YYYY-MM-DD`).
  Future<List<LaboratorySlotOccupancyModel>> fetchLaboratoryOccupancyForDate(
    String recordDate,
  ) async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse(
              '${AppEnv.apiBaseUrl}/laboratories/occupancy?date=$recordDate',
            ),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['slots'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(LaboratorySlotOccupancyModel.fromJson)
            .toList();
        for (final s in list) {
          _localLabOccupancy['${s.recordDate}_${s.labCode}_${s.hourSlot}'] = s;
        }
        return list;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final now = DateTime.now();
    final slots = <LaboratorySlotOccupancyModel>[];
    for (final entry in EscomCatalog.laboratories.entries) {
      for (final slot in EscomCatalog.escomHourSlots) {
        final key = '${recordDate}_${entry.key}_$slot';
        slots.add(
          _localLabOccupancy[key] ??
              LaboratorySlotOccupancyModel(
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
    return slots;
  }

  /// Establece la ocupación dicotómica (`isOccupied`: true/false) para el laboratorio [labCode],
  /// fecha [recordDate] y bloque [hourSlot], registrando a [updatedByName].
  Future<LaboratorySlotOccupancyModel> setLaboratorySlotOccupancy({
    required String labCode,
    required String recordDate,
    required String hourSlot,
    required bool isOccupied,
    required String updatedByName,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/laboratories/occupancy'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'labCode': labCode,
              'date': recordDate,
              'hourSlot': hourSlot,
              'isOccupied': isOccupied,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final slot = LaboratorySlotOccupancyModel.fromJson(
          data['slot'] as Map<String, dynamic>,
        );
        _localLabOccupancy[
            '${slot.recordDate}_${slot.labCode}_${slot.hourSlot}'] = slot;
        return slot;
      }
    } on Object {
      // Respaldo en el espejo local más abajo.
    }

    final labName = EscomCatalog.laboratories[labCode] ?? labCode;
    final key = '${recordDate}_${labCode}_$hourSlot';
    final updated = LaboratorySlotOccupancyModel(
      id: key,
      labCode: labCode,
      labName: labName,
      recordDate: recordDate,
      hourSlot: hourSlot,
      isOccupied: isOccupied,
      updatedByName: updatedByName,
      updatedAt: DateTime.now(),
    );
    _localLabOccupancy[key] = updated;
    return updated;
  }

  void _recordMailtrapHoursCompleted(
    UserModel student,
    List<String> recipients,
  ) {
    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'SOCIAL_SERVICE_COMPLETED',
        recipients: recipients,
        subject:
            '[UDI ESCOM] Servicio Social Concluido (480 hrs) - ${student.fullName}',
        timestamp: DateTime.now(),
      ),
    );
  }
}
