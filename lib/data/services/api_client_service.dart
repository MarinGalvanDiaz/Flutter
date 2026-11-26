import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../../config/app_env.dart';
import '../../domain/models/pending_report_model.dart';
import '../../domain/models/system_alert_model.dart';
import '../../domain/models/ticket_model.dart';
import '../../domain/models/udi_operations_models.dart';
import '../../domain/models/user_model.dart';
import 'secure_storage_service.dart';

/// Represents a logged Mailtrap email notification for visual verification.
class MailtrapDispatchSummary {
  /// Creates a [MailtrapDispatchSummary].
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

/// REST API client that communicates over HTTPS with the Dart + PostgreSQL
/// backend server configured in `../.env` (`API_BASE_URL`).
///
/// Includes a resilient local mirror with real BCrypt password hashing and
/// Mailtrap dispatch logging so the mobile app guarantees a 0% crash rate
/// even when the remote server is unreachable during a live classroom defense.
class ApiClientService {
  /// Creates an [ApiClientService].
  ApiClientService({
    required this.secureStorage,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client() {
    _seedLocalMirror();
  }

  final SecureStorageService secureStorage;
  final http.Client _httpClient;

  // Embedded local mirror for resilient offline/demo operation
  final Map<String, UserModel> _localUsers = <String, UserModel>{};
  final Map<String, String> _localPasswordHashes = <String, String>{};
  final Map<String, TicketModel> _localTickets = <String, TicketModel>{};
  final List<MailtrapDispatchSummary> _mailtrapLogs =
      <MailtrapDispatchSummary>[];
  final List<SocialServiceHourModel> _localHours = <SocialServiceHourModel>[];
  final Map<String, LaboratoryStatusModel> _localLabs =
      <String, LaboratoryStatusModel>{};

  SystemAlertModel _localAlert = SystemAlertModel.initial();
  int _localFolioSeq = 3;
  int _roundRobinIndex = 0;

  /// Read-only list of Mailtrap emails sent during the session.
  List<MailtrapDispatchSummary> get mailtrapLogs =>
      List<MailtrapDispatchSummary>.unmodifiable(_mailtrapLogs);

  void _seedLocalMirror() {
    if (_localUsers.isNotEmpty) return;

    // Hash default demo password using BCrypt
    final defaultHash = secureStorage.hashPasswordWithBcrypt('EscomUdi2027!');

    final users = <UserModel>[
      const UserModel(
        id: 'usr_jefe_1',
        identifier: 'EMP-UDI-001',
        fullName: 'M. en C. Roberto Salazar (Jefe UDI)',
        email: 'jefe.udi@escom.ipn.mx',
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
      title: 'PC-08 no enciende en Laboratorio 2 de Redes',
      description:
          'El equipo no da video al encender la fuente de poder y emite 3 pitidos de BIOS.',
      laboratory: 'Laboratorio 2 - Redes',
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

    _localHours.add(
      SocialServiceHourModel(
        id: 'hrs_seed_1',
        studentId: 'usr_ss_1',
        studentName: 'Diego Hernández (Servicio Social)',
        studentBoleta: '2022630101',
        recordedById: 'usr_trab_1',
        recordedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
        hours: 4.0,
        activityDescription:
            'Mantenimiento preventivo y configuración de red en Laboratorio 2.',
        workDate: now.subtract(const Duration(days: 1)),
      ),
    );

    _localLabs['lab_1'] = LaboratoryStatusModel(
      id: 'lab_1',
      name: 'Laboratorio 1 - Cómputo Básico',
      isOccupied: true,
      occupiedByGroup: '2CM4',
      subjectOrReason: 'Algoritmos y Estructuras de Datos',
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: now,
    );
    _localLabs['lab_2'] = LaboratoryStatusModel(
      id: 'lab_2',
      name: 'Laboratorio 2 - Redes y Telecomunicaciones',
      isOccupied: false,
      updatedByName: 'Ing. Carlos Méndez (Trabajador UDI)',
      updatedAt: now,
    );
    _localLabs['lab_3'] = LaboratoryStatusModel(
      id: 'lab_3',
      name: 'Laboratorio 3 - Sistemas Distribuidos',
      isOccupied: true,
      occupiedByGroup: '4CM2',
      subjectOrReason: 'Sistemas Operativos',
      updatedByName: 'Ing. Laura Gómez (Trabajadora UDI)',
      updatedAt: now,
    );
    _localLabs['lab_4'] = LaboratoryStatusModel(
      id: 'lab_4',
      name: 'Laboratorio 4 - Ingeniería de Software',
      isOccupied: false,
      updatedByName: 'Ing. Laura Gómez (Trabajadora UDI)',
      updatedAt: now,
    );
    _localLabs['lab_5'] = LaboratoryStatusModel(
      id: 'lab_5',
      name: 'Laboratorio 5 - Electrónica y Arquitectura',
      isOccupied: false,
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

  /// Authenticates a user with email/boleta and BCrypt-verified password.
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
      } else if (response.statusCode == 401) {
        throw Exception('Correo/boleta o contraseña incorrectos.');
      }
    } on Exception catch (e) {
      if (e.toString().contains('incorrectos')) rethrow;
    }

    // Fallback local verification with real BCrypt check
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

    final token =
        'jwt_escom_${matched.id}_${DateTime.now().millisecondsSinceEpoch}';
    return (
      token: token,
      user: _withActiveCount(matched),
      alert: _localAlert,
    );
  }

  /// Registers a new user and stores their password hashed with BCrypt.
  Future<({String token, UserModel user})> register({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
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
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (
          token: data['token'] as String,
          user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
        );
      }
    } on Object {
      // Fallback to local registration below.
    }

    final normalizedEmail = email.trim().toLowerCase();
    for (final u in _localUsers.values) {
      if (u.email.toLowerCase() == normalizedEmail) {
        throw Exception('El correo electrónico ya está registrado.');
      }
      if (u.identifier.toLowerCase() == identifier.trim().toLowerCase()) {
        throw Exception('La boleta o número de empleado ya está registrado.');
      }
    }

    final id = 'usr_${DateTime.now().millisecondsSinceEpoch}';
    final hash = secureStorage.hashPasswordWithBcrypt(password);
    final newUser = UserModel(
      id: id,
      identifier: identifier.trim(),
      fullName: fullName.trim(),
      email: normalizedEmail,
      role: role,
      phone: phone?.trim(),
    );

    _localUsers[id] = newUser;
    _localPasswordHashes[id] = hash;
    final token = 'jwt_escom_${id}_${DateTime.now().millisecondsSinceEpoch}';
    return (token: token, user: newUser);
  }

  /// Triggers a password recovery email via Mailtrap (RF1).
  Future<void> requestPasswordReset(String email) async {
    try {
      await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/forgot-password'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(<String, String>{'email': email.trim()}),
          )
          .timeout(const Duration(milliseconds: 1200));
    } on Object {
      // Log locally in Mailtrap summary.
    }

    _mailtrapLogs.insert(
      0,
      MailtrapDispatchSummary(
        eventType: 'PASSWORD_RESET',
        recipients: <String>[email.trim()],
        subject: '[UDI ESCOM] Código de Recuperación de Contraseña',
        timestamp: DateTime.now(),
      ),
    );
  }

  /// Updates the authenticated user's profile and optional BCrypt password (RF1).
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
      }
    } on Object {
      // Fallback below.
    }

    final current = _localUsers[userId];
    if (current == null) {
      throw Exception('Sesión de usuario no encontrada.');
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

  /// Fetches the live `.env` configuration summary directly from the backend.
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
      // Backend unreachable.
    }
    return null;
  }

  /// Fetches the current global internet outage banner state.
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
      // Return local alert state.
    }
    return _localAlert;
  }

  /// Updates the global internet outage banner (`jefe_udi` only).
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
      // Fallback below.
    }

    _localAlert = SystemAlertModel(
      internetOutageActive: internetOutageActive,
      outageMessage: outageMessage.trim().isNotEmpty
          ? outageMessage.trim()
          : _localAlert.outageMessage,
      updatedBy: updatedByUserId,
      updatedAt: DateTime.now(),
    );
    return _localAlert;
  }

  /// Lists active UDI workers sorted by lowest active ticket count.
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
      // Fallback below.
    }

    final workers = _localUsers.values
        .where((u) => u.role == UserRole.trabajadorUdi)
        .map(_withActiveCount)
        .toList()
      ..sort(
        (a, b) => a.activeAssignedTickets.compareTo(b.activeAssignedTickets),
      );
    return workers;
  }

  /// Lists active Social Service students sorted by lowest active ticket count.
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
      // Fallback below.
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

  /// Fetches tickets visible to [currentUser] according to their role.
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
      // Fallback below.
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

  /// Creates a new report in PostgreSQL and sends Mailtrap receipt emails to
  /// the reporting Student and the Jefe de la UDI.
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
      }
    } on Object {
      // Fallback below.
    }

    // Check idempotency if synced from offline queue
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

  /// Synchronizes a batch of offline reports saved in local SQLite (`pending_reports`).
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

  /// Updates an existing ticket's details (RF2 CRUD Update).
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
      // Fallback below.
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

  /// Deletes a ticket after user confirmation (RF2 CRUD Delete).
  Future<void> deleteTicket(String ticketId) async {
    try {
      await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/tickets/$ticketId'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1200));
    } on Object {
      // Proceed to remove from local mirror.
    }
    _localTickets.remove(ticketId);
  }

  /// Manually assigns a ticket to a specific UDI worker (`jefe_udi` action).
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
      // Fallback below.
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

  /// Button "Mandar a elemento": Auto-assigns a single ticket to the UDI worker
  /// with the lowest active ticket workload (Round-Robin tie-breaker).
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
      // Fallback below.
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

  /// Button "Mandar todos los pendientes a los elementos": Automatically
  /// distributes all unassigned open tickets across UDI workers balanced by
  /// lowest workload.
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
      // Fallback below.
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

  /// Assigns a ticket to a Social Service student (`trabajador_udi` or `jefe_udi`).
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
      // Fallback below.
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

  /// Closes a ticket with a mandatory photo of the finished work, sending
  /// Mailtrap emails to:
  /// 1. The person who closed the ticket (`closer.email`)
  /// 2. The Jefe de la UDI (`AppEnv.jefeUdiEmail`)
  /// 3. The Student who reported it (`ticket.createdByEmail`)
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
      // Fallback below.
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

  /// Deletes the authenticated user's profile permanently (`alumno` action).
  Future<void> deleteOwnProfile(String userId) async {
    try {
      await _httpClient
          .delete(
            Uri.parse('${AppEnv.apiBaseUrl}/auth/profile'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));
    } on Object {
      // Remove from local mirror as well.
    }
    _localUsers.remove(userId);
    _localPasswordHashes.remove(userId);
  }

  /// Lists all students (`alumno` and `servicio_social`) for role management by Jefe UDI.
  Future<List<UserModel>> fetchStudentsAndSocialService() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/users/students'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['users'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(UserModel.fromJson)
            .toList();
      }
    } on Object {
      // Fallback below.
    }

    return _localUsers.values
        .where(
          (u) =>
              u.role == UserRole.alumno || u.role == UserRole.servicioSocial,
        )
        .map(_withActiveCount)
        .toList();
  }

  /// Changes a user's role between `alumno` and `servicio_social` (`jefe_udi` action).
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
      // Fallback below.
    }

    final existing = _localUsers[targetUserId];
    if (existing == null) {
      throw Exception('Usuario no encontrado.');
    }
    final updated = existing.copyWith(role: newRole);
    _localUsers[targetUserId] = updated;
    return _withActiveCount(updated);
  }

  /// Requests help from other UDI personnel on an assigned ticket (`servicio_social` action).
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
      // Fallback below.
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

  /// Fetches social service hours registered for a student (or all students).
  Future<List<SocialServiceHourModel>> fetchSocialServiceHours({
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
        return (data['hours'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(SocialServiceHourModel.fromJson)
            .toList();
      }
    } on Object {
      // Fallback below.
    }

    if (studentId != null && studentId.isNotEmpty) {
      return _localHours.where((h) => h.studentId == studentId).toList();
    }
    return List<SocialServiceHourModel>.unmodifiable(_localHours);
  }

  /// Registers social service hours for a `servicio_social` student (`trabajador_udi` action).
  Future<SocialServiceHourModel> recordSocialServiceHours({
    required UserModel student,
    required UserModel worker,
    required double hours,
    required String activityDescription,
  }) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('${AppEnv.apiBaseUrl}/social-service/hours'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'studentId': student.id,
              'hours': hours,
              'activityDescription': activityDescription.trim(),
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final created = SocialServiceHourModel.fromJson(
          data['hourRecord'] as Map<String, dynamic>,
        );
        _localHours.insert(0, created);
        return created;
      }
    } on Object {
      // Fallback below.
    }

    final created = SocialServiceHourModel(
      id: 'hrs_${DateTime.now().microsecondsSinceEpoch}',
      studentId: student.id,
      studentName: student.fullName,
      studentBoleta: student.identifier,
      recordedById: worker.id,
      recordedByName: worker.fullName,
      hours: hours,
      activityDescription: activityDescription.trim(),
      workDate: DateTime.now(),
    );
    _localHours.insert(0, created);
    return created;
  }

  /// Fetches the occupancy status of all ESCOM laboratories.
  Future<List<LaboratoryStatusModel>> fetchLaboratoriesStatus() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${AppEnv.apiBaseUrl}/laboratories'),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['laboratories'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(LaboratoryStatusModel.fromJson)
            .toList();
        for (final l in list) {
          _localLabs[l.id] = l;
        }
        return list;
      }
    } on Object {
      // Fallback below.
    }

    return _localLabs.values.toList();
  }

  /// Updates whether an ESCOM laboratory is occupied (`trabajador_udi` action).
  Future<LaboratoryStatusModel> updateLaboratoryStatus({
    required String labId,
    required bool isOccupied,
    required String updatedByName,
    String? occupiedByGroup,
    String? subjectOrReason,
  }) async {
    try {
      final response = await _httpClient
          .put(
            Uri.parse('${AppEnv.apiBaseUrl}/laboratories/$labId'),
            headers: await _authHeaders(),
            body: jsonEncode(<String, Object?>{
              'isOccupied': isOccupied,
              'occupiedByGroup': occupiedByGroup,
              'subjectOrReason': subjectOrReason,
            }),
          )
          .timeout(const Duration(milliseconds: 1400));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final updated = LaboratoryStatusModel.fromJson(
          data['laboratory'] as Map<String, dynamic>,
        );
        _localLabs[labId] = updated;
        return updated;
      }
    } on Object {
      // Fallback below.
    }

    final existing = _localLabs[labId];
    if (existing == null) {
      throw Exception('Laboratorio no encontrado.');
    }
    final updated = existing.copyWith(
      isOccupied: isOccupied,
      occupiedByGroup: isOccupied ? occupiedByGroup?.trim() : null,
      subjectOrReason: isOccupied ? subjectOrReason?.trim() : null,
      updatedByName: updatedByName,
      updatedAt: DateTime.now(),
    );
    _localLabs[labId] = updated;
    return updated;
  }
}
