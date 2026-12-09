import 'dart:convert';
import 'dart:math';
import 'package:shelf/shelf.dart';
import 'package:shelf_cors_headers/shelf_cors_headers.dart';
import 'package:shelf_router/shelf_router.dart';

import '../config/env_config.dart';
import '../models/backend_models.dart';
import '../repositories/database_repository.dart';
import '../security/jwt_service.dart';
import '../security/password_hasher.dart';
import '../services/mailtrap_service.dart';

/// Construye el enrutador completo de la API REST y la cadena de middlewares de
/// seguridad para el backend de gestión de incidencias de la UDI ESCOM.
class ApiRouter {
  /// Crea un [ApiRouter] con todos los servicios requeridos inyectados.
  ApiRouter({
    required this.config,
    required this.repository,
    required this.jwtService,
    required this.passwordHasher,
    required this.mailtrapService,
  });

  final EnvConfig config;
  final DatabaseRepository repository;
  final JwtService jwtService;
  final PasswordHasher passwordHasher;
  final MailtrapService mailtrapService;

  /// Devuelve el [Handler] raíz de Shelf con CORS, manejo global de errores,
  /// encabezados de seguridad HTTP y todas las rutas JSON de `/api/v1`.
  Handler get handler {
    final router = Router()
      ..get('/api/v1/health', _handleHealth)
      ..get('/api/v1/alerts/internet-outage', _handleGetInternetOutage)
      ..put('/api/v1/alerts/internet-outage', _handleUpdateInternetOutage)
      ..post('/api/v1/auth/login', _handleLogin)
      ..post('/api/v1/auth/register', _handleRegister)
      ..post('/api/v1/auth/verify-email', _handleVerifyEmail)
      ..post('/api/v1/auth/resend-verification', _handleResendVerification)
      ..post('/api/v1/auth/forgot-password', _handleForgotPassword)
      ..post('/api/v1/auth/reset-password', _handleResetPassword)
      ..get('/api/v1/auth/me', _handleGetMe)
      ..put('/api/v1/auth/profile', _handleUpdateProfile)
      ..delete('/api/v1/auth/profile', _handleDeleteOwnProfile)
      ..get('/api/v1/users/workers', _handleListWorkers)
      ..get('/api/v1/users/pending-workers', _handleListPendingWorkers)
      ..post('/api/v1/users/<id>/approve', _handleApproveWorker)
      ..delete('/api/v1/users/<id>/reject', _handleRejectWorker)
      ..get('/api/v1/users/social-service', _handleListSocialService)
      ..get('/api/v1/users/students', _handleListStudentsAndSocialService)
      ..put('/api/v1/users/<id>/role', _handleChangeUserRole)
      ..get('/api/v1/tickets', _handleListTickets)
      ..post('/api/v1/tickets', _handleCreateTicket)
      ..post('/api/v1/tickets/sync', _handleBatchSyncOfflineTickets)
      ..post('/api/v1/tickets/auto-assign-all', _handleAutoAssignAll)
      ..get('/api/v1/tickets/check-duplicate', _handleCheckDuplicateTicket)
      ..get('/api/v1/tickets/<id>', _handleGetTicketById)
      ..put('/api/v1/tickets/<id>', _handleUpdateTicket)
      ..delete('/api/v1/tickets/<id>', _handleDeleteTicket)
      ..post('/api/v1/tickets/<id>/assign-worker', _handleAssignWorker)
      ..post('/api/v1/tickets/<id>/auto-assign', _handleAutoAssignSingle)
      ..post(
        '/api/v1/tickets/<id>/assign-social-service',
        _handleAssignSocialService,
      )
      ..post('/api/v1/tickets/<id>/request-help', _handleRequestHelpOnTicket)
      ..post('/api/v1/tickets/<id>/close', _handleCloseTicket)
      ..get('/api/v1/social-service/registrar', _handleGetHoursRegistrar)
      ..put('/api/v1/social-service/registrar', _handleSetHoursRegistrar)
      ..get('/api/v1/social-service/hours', _handleListSocialServiceHours)
      ..post('/api/v1/social-service/hours', _handleRecordSocialServiceHours)
      ..put(
        '/api/v1/social-service/hours/<id>',
        _handleUpdateSocialServiceHours,
      )
      ..delete(
        '/api/v1/social-service/hours/<id>',
        _handleDeleteSocialServiceHours,
      )
      ..get('/api/v1/laboratories/occupancy', _handleGetLaboratoryOccupancy)
      ..put('/api/v1/laboratories/occupancy', _handleSetLaboratoryOccupancy)
      ..get('/api/v1/notifications', _handleListUserNotifications)
      ..get('/api/v1/emails/logs', _handleListEmailLogs);

    return const Pipeline()
        .addMiddleware(corsHeaders())
        .addMiddleware(_securityAndErrorMiddleware)
        .addHandler(router.call);
  }

  /// Middleware que inyecta encabezados de seguridad HTTP y traduce excepciones a respuestas JSON.
  Middleware get _securityAndErrorMiddleware {
    return (Handler innerHandler) {
      return (Request request) async {
        try {
          final response = await innerHandler(request);
          return response.change(
            headers: <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
              'X-Content-Type-Options': 'nosniff',
              'X-Frame-Options': 'DENY',
              'Strict-Transport-Security':
                  'max-age=31536000; includeSubDomains',
            },
          );
        } on FormatException catch (e) {
          return _jsonResponse(
            400,
            <String, Object?>{
              'error': 'Formato de solicitud inválido',
              'message': e.message,
            },
          );
        } on ArgumentError catch (e) {
          return _jsonResponse(
            400,
            <String, Object?>{
              'error': 'Error de validación',
              'message': e.message.toString(),
            },
          );
        } on Object catch (e) {
          return _jsonResponse(
            500,
            <String, Object?>{
              'error': 'Error interno del servidor',
              'message': e.toString(),
            },
          );
        }
      };
    };
  }

  /// Verifica el estado de salud del servicio y, fuera de producción, expone el estado de Mailtrap.
  Future<Response> _handleHealth(Request request) async {
    final alert = await repository.getSystemAlert();
    final liveConfig = EnvConfig.load();
    final user = liveConfig.mailtrapUser;
    final pass = liveConfig.mailtrapPass;
    final token = liveConfig.mailtrapApiToken;

    final hasRealSmtp = user.isNotEmpty &&
        pass.isNotEmpty &&
        !user.contains('placeholder') &&
        !pass.contains('placeholder');
    final hasRealToken = token.isNotEmpty && !token.contains('placeholder');

    String maskedUser = 'No configurado (placeholder)';
    if (hasRealSmtp) {
      maskedUser = user.length > 4
          ? '${user.substring(0, 4)}*** (${user.length} chars)'
          : '*** (${user.length} chars)';
    } else if (hasRealToken) {
      maskedUser = 'API Token activo (${token.length} chars)';
    }

    return _jsonResponse(200, <String, Object?>{
      'status': 'ok',
      'service': 'UDI ESCOM Incidence API',
      'internetOutageActive': alert.internetOutageActive,
      if (!liveConfig.isProduction)
        'envLoaded': <String, Object?>{
          'mailtrapHost': liveConfig.mailtrapHost,
          'mailtrapPort': liveConfig.mailtrapPort,
          'mailtrapFromEmail': liveConfig.mailtrapFromEmail,
          'jefeUdiEmail': liveConfig.jefeUdiEmail,
          'mailtrapConfigured': hasRealSmtp || hasRealToken,
          'mailtrapMode': hasRealToken
              ? 'Mailtrap HTTP API (Credenciales Reales)'
              : (hasRealSmtp
                  ? 'Mailtrap SMTP Real (${liveConfig.mailtrapHost}:${liveConfig.mailtrapPort})'
                  : 'Modo Sandbox / Placeholder (Edita y guarda ../.env)'),
          'mailtrapUserPreview': maskedUser,
        },
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Obtiene el estado actual del aviso global de falla de internet.
  Future<Response> _handleGetInternetOutage(Request request) async {
    final alert = await repository.getSystemAlert();
    return _jsonResponse(200, alert.toJson());
  }

  /// Activa, desactiva o actualiza el mensaje del aviso global de falla de internet (solo `jefe_udi`).
  Future<Response> _handleUpdateInternetOutage(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede activar o desactivar el aviso de falla general en internet.',
      );
    }

    final body = await _readJsonBody(request);
    final active = body['internetOutageActive'] as bool? ?? false;
    final message = (body['outageMessage'] as String?)?.trim();

    final updated = await repository.updateSystemAlert(
      internetOutageActive: active,
      outageMessage: (message != null && message.isNotEmpty)
          ? message
          : 'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.',
      updatedByUserId: claims.userId,
    );

    return _jsonResponse(200, updated.toJson());
  }

  /// Autentica al usuario por correo o boleta/no. empleado y emite un token JWT.
  ///
  /// Exige que el correo esté verificado y, en caso de `trabajador_udi`, que el
  /// Jefe de la UDI haya aprobado previamente la cuenta.
  Future<Response> _handleLogin(Request request) async {
    final body = await _readJsonBody(request);
    final emailOrId = (body['email'] as String? ?? '').trim();
    final password = body['password'] as String? ?? '';

    if (emailOrId.isEmpty || password.isEmpty) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Credenciales incompletas',
        'message': 'Ingresa tu correo institucional o boleta y tu contraseña.',
      });
    }

    var user = await repository.findUserByEmail(emailOrId);
    user ??= await repository.findUserByIdentifier(emailOrId);

    if (user == null ||
        !passwordHasher.verifyPassword(password, user.passwordHash)) {
      return _jsonResponse(401, <String, Object?>{
        'error': 'Credenciales inválidas',
        'message': 'Correo/boleta o contraseña incorrectos.',
      });
    }

    if (!user.emailVerified) {
      return _jsonResponse(403, <String, Object?>{
        'error': 'EMAIL_NOT_VERIFIED',
        'email': user.email,
        'role': user.role,
        'message':
            'Debes verificar tu correo electrónico con el código enviado antes de iniciar sesión.',
      });
    }

    if (!user.isApproved) {
      return _jsonResponse(403, <String, Object?>{
        'error': 'PENDING_JEFE_APPROVAL',
        'message':
            'Tu correo ya fue verificado, pero tu cuenta de Trabajador UDI está pendiente de aprobación por el Jefe de la UDI.',
      });
    }

    final token = jwtService.generateToken(
      userId: user.id,
      email: user.email,
      role: user.role,
      fullName: user.fullName,
      identifier: user.identifier,
    );

    final alert = await repository.getSystemAlert();

    return _jsonResponse(200, <String, Object?>{
      'token': token,
      'user': user.toSafeJson(),
      'systemAlert': alert.toJson(),
    });
  }

  /// Genera un código numérico aleatorio de 6 dígitos usando [Random.secure].
  String _generateSixDigitCode() {
    final rng = Random.secure();
    return (100000 + rng.nextInt(900000)).toString();
  }

  /// Registra una nueva cuenta de `alumno` o `trabajador_udi` y envía código de verificación.
  ///
  /// Bloquea el autorregistro de `jefe_udi` (administrado en BD) y `servicio_social`
  /// (asignado por el Jefe). Permite reintentar registros pendientes no verificados.
  Future<Response> _handleRegister(Request request) async {
    final body = await _readJsonBody(request);
    final identifier = (body['identifier'] as String? ?? '').trim();
    final fullName = (body['fullName'] as String? ?? '').trim();
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final password = body['password'] as String? ?? '';
    final role = (body['role'] as String? ?? UserRoles.alumno).trim();
    final phone = (body['phone'] as String?)?.trim();

    if (role == UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'El Jefe de la UDI no cuenta con registro; su acceso solo se administra directamente en la base de datos.',
      );
    }

    if (role == UserRoles.servicioSocial) {
      return _forbiddenResponse(
        'El rol de Servicio Social es asignado por el Jefe de la UDI a partir de una cuenta de Alumno ESCOM.',
      );
    }

    if (role != UserRoles.alumno && role != UserRoles.trabajadorUdi) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Rol inválido',
        'message':
            'Solo se permite el registro de Alumno ESCOM o Trabajador de la UDI.',
      });
    }

    if (identifier.isEmpty ||
        fullName.isEmpty ||
        email.isEmpty ||
        !email.contains('@') ||
        password.length < 8) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Datos inválidos',
        'message':
            'Completa boleta/no. empleado, nombre, correo válido y contraseña de mínimo 8 caracteres.',
      });
    }

    final existingEmail = await repository.findUserByEmail(email);
    final existingId = await repository.findUserByIdentifier(identifier);

    if (existingEmail != null && existingEmail.emailVerified) {
      return _jsonResponse(409, <String, Object?>{
        'error': 'Usuario duplicado',
        'message': 'El correo electrónico ya está registrado.',
      });
    }

    if (existingId != null && existingId.emailVerified) {
      return _jsonResponse(409, <String, Object?>{
        'error': 'Identificador duplicado',
        'message': 'La boleta o número de empleado ya está registrado.',
      });
    }

    if (existingEmail != null &&
        existingId != null &&
        existingEmail.id != existingId.id) {
      return _jsonResponse(409, <String, Object?>{
        'error': 'Identificador en uso',
        'message':
            'El correo o identificador coincide con otra solicitud pendiente distinta.',
      });
    }

    final passwordHash = passwordHasher.hashPassword(password);
    final verificationCode = _generateSixDigitCode();
    final expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 15));
    final requiresJefeApproval = role == UserRoles.trabajadorUdi;

    final pendingExisting = existingEmail ?? existingId;
    UserRecord pendingUser;
    if (pendingExisting != null && !pendingExisting.emailVerified) {
      final refreshed = await repository.updatePendingRegistration(
        userId: pendingExisting.id,
        identifier: identifier,
        fullName: fullName,
        email: email,
        passwordHash: passwordHash,
        role: role,
        verificationCode: verificationCode,
        verificationExpiresAt: expiresAt,
        phone: phone,
      );
      pendingUser = refreshed ?? pendingExisting;
    } else {
      pendingUser = await repository.createUser(
        identifier: identifier,
        fullName: fullName,
        email: email,
        passwordHash: passwordHash,
        role: role,
        phone: phone,
        emailVerified: false,
        isApproved: !requiresJefeApproval,
        verificationCode: verificationCode,
        verificationExpiresAt: expiresAt,
      );
    }

    await mailtrapService.sendRegistrationVerificationEmail(
      email: pendingUser.email,
      fullName: pendingUser.fullName,
      verificationCode: verificationCode,
      role: pendingUser.role,
    );

    return _jsonResponse(201, <String, Object?>{
      'requiresEmailVerification': true,
      'requiresJefeApproval': requiresJefeApproval,
      'email': pendingUser.email,
      'role': pendingUser.role,
      'user': pendingUser.toSafeJson(),
      'message':
          'Hemos enviado un código de verificación de 6 dígitos a ${pendingUser.email}. Ingresa el código para completar tu registro.',
    });
  }

  /// Valida el código de verificación de 6 dígitos enviado al correo del usuario.
  ///
  /// Para alumnos emite el JWT de sesión inmediata; para trabajadores de la UDI
  /// notifica al Jefe de la UDI para su aprobación final.
  Future<Response> _handleVerifyEmail(Request request) async {
    final body = await _readJsonBody(request);
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final code = (body['code'] as String? ?? '').trim();

    if (email.isEmpty || code.length < 4) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Datos incompletos',
        'message': 'Ingresa tu correo y el código de verificación de 6 dígitos.',
      });
    }

    final user = await repository.findUserByEmail(email);
    if (user == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Solicitud no encontrada',
        'message': 'No se encontró un registro pendiente para ese correo.',
      });
    }

    if (user.emailVerified) {
      if (!user.isApproved) {
        return _jsonResponse(200, <String, Object?>{
          'verified': true,
          'pendingApproval': true,
          'user': user.toSafeJson(),
          'message':
              'Tu correo ya está verificado. Tu cuenta de Trabajador UDI sigue pendiente de aprobación por el Jefe de la UDI.',
        });
      }
      return _jsonResponse(200, <String, Object?>{
        'verified': true,
        'pendingApproval': false,
        'user': user.toSafeJson(),
        'message': 'Tu correo ya fue verificado. Puedes iniciar sesión.',
      });
    }

    final expectedCode = user.verificationCode;
    final expiresAt = user.verificationExpiresAt;
    final now = DateTime.now().toUtc();

    if (expectedCode == null || expectedCode != code) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'INVALID_VERIFICATION_CODE',
        'message': 'El código de verificación ingresado es incorrecto.',
      });
    }

    if (expiresAt != null && now.isAfter(expiresAt)) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'VERIFICATION_CODE_EXPIRED',
        'message':
            'El código de verificación ha expirado. Solicita un nuevo código.',
      });
    }

    final verifiedUser = await repository.markEmailVerified(user.id) ??
        user.copyWith(emailVerified: true, clearVerificationCode: true);

    if (!verifiedUser.isApproved) {
      final jefeEmail =
          await repository.getPrimaryJefeEmail(config.jefeUdiEmail);
      final notified =
          await mailtrapService.sendWorkerApprovalRequestToJefeEmail(
        worker: verifiedUser,
        jefeEmailOverride: jefeEmail,
      );
      return _jsonResponse(200, <String, Object?>{
        'verified': true,
        'pendingApproval': true,
        'user': verifiedUser.toSafeJson(),
        'mailtrapNotified': notified,
        'message':
            'Correo verificado correctamente. Tu solicitud como Trabajador de la UDI fue enviada al Jefe de la UDI para su aprobación.',
      });
    }

    final token = jwtService.generateToken(
      userId: verifiedUser.id,
      email: verifiedUser.email,
      role: verifiedUser.role,
      fullName: verifiedUser.fullName,
      identifier: verifiedUser.identifier,
    );
    final alert = await repository.getSystemAlert();

    return _jsonResponse(200, <String, Object?>{
      'verified': true,
      'pendingApproval': false,
      'token': token,
      'user': verifiedUser.toSafeJson(),
      'systemAlert': alert.toJson(),
      'message': 'Correo verificado exitosamente. Registro completado.',
    });
  }

  /// Genera y reenvía un nuevo código de verificación para registros aún no verificados.
  Future<Response> _handleResendVerification(Request request) async {
    final body = await _readJsonBody(request);
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    if (email.isEmpty) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Correo requerido',
        'message': 'Ingresa el correo electrónico a verificar.',
      });
    }

    final user = await repository.findUserByEmail(email);
    if (user == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Usuario no encontrado',
        'message': 'No existe un registro pendiente con ese correo.',
      });
    }

    if (user.emailVerified) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Correo ya verificado',
        'message': 'Este correo electrónico ya fue verificado anteriormente.',
      });
    }

    final newCode = _generateSixDigitCode();
    final expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 15));
    await repository.setVerificationCode(
      userId: user.id,
      verificationCode: newCode,
      verificationExpiresAt: expiresAt,
    );

    await mailtrapService.sendRegistrationVerificationEmail(
      email: user.email,
      fullName: user.fullName,
      verificationCode: newCode,
      role: user.role,
    );

    return _jsonResponse(200, <String, Object?>{
      'email': user.email,
      'message':
          'Se envió un nuevo código de verificación de 6 dígitos a ${user.email}.',
    });
  }

  /// Inicia la recuperación de contraseña enviando un código temporal de 6 dígitos
  /// y respondiendo de forma uniforme para no revelar si el correo existe.
  Future<Response> _handleForgotPassword(Request request) async {
    final body = await _readJsonBody(request);
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Correo requerido',
        'message': 'Proporciona tu correo institucional para recuperar acceso.',
      });
    }

    final user = await repository.findUserByEmail(email);
    if (user != null) {
      final resetCode = _generateSixDigitCode();
      final resetHash = passwordHasher.hashPassword('udi-reset-$resetCode');
      final expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 15));
      await repository.setPasswordResetToken(
        userId: user.id,
        resetTokenHash: resetHash,
        expiresAt: expiresAt,
      );
      await mailtrapService.sendPasswordResetEmail(
        email: user.email,
        fullName: user.fullName,
        resetCode: resetCode,
      );
    }

    return _jsonResponse(200, <String, Object?>{
      'message':
          'Si el correo existe en el padrón de la ESCOM, se ha enviado un código de recuperación vía Mailtrap.',
    });
  }

  /// Verifica el código de recuperación vigente y actualiza la contraseña del usuario.
  Future<Response> _handleResetPassword(Request request) async {
    final body = await _readJsonBody(request);
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final code = (body['code'] as String? ?? '').trim();
    final newPassword = body['newPassword'] as String? ?? '';

    if (email.isEmpty || code.length < 6 || newPassword.length < 8) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Datos inválidos',
        'message':
            'Ingresa tu correo, el código de 6 dígitos y una nueva contraseña de al menos 8 caracteres.',
      });
    }

    final user = await repository.findUserByEmail(email);
    if (user == null || user.resetTokenHash == null) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'RESET_CODE_INVALID',
        'message': 'El código de recuperación es incorrecto o no fue solicitado.',
      });
    }

    if (user.resetTokenExpiresAt != null &&
        DateTime.now().toUtc().isAfter(user.resetTokenExpiresAt!)) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'RESET_CODE_EXPIRED',
        'message':
            'El código de recuperación ha expirado. Solicita uno nuevo.',
      });
    }

    if (!passwordHasher.verifyPassword(
      'udi-reset-$code',
      user.resetTokenHash!,
    )) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'RESET_CODE_INVALID',
        'message': 'El código de recuperación ingresado es incorrecto.',
      });
    }

    final newHash = passwordHasher.hashPassword(newPassword);
    await repository.completePasswordReset(
      userId: user.id,
      newPasswordHash: newHash,
    );

    return _jsonResponse(200, <String, Object?>{
      'reset': true,
      'message':
          'Tu contraseña ha sido actualizada correctamente. Ya puedes iniciar sesión.',
    });
  }

  /// Devuelve el perfil seguro del usuario autenticado actualmente.
  Future<Response> _handleGetMe(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final user = await repository.findUserById(claims.userId);
    if (user == null) return _unauthorizedResponse();

    return _jsonResponse(200, <String, Object?>{
      'user': user.toSafeJson(),
    });
  }

  /// Actualiza nombre, teléfono, avatar o contraseña del usuario autenticado
  /// (bloqueado para `jefe_udi`, cuya cuenta se administra en base de datos).
  Future<Response> _handleUpdateProfile(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role == UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'La cuenta del Jefe de la UDI solo puede modificarse directamente en la base de datos.',
      );
    }

    final body = await _readJsonBody(request);
    final fullName = body['fullName'] as String?;
    final phone = body['phone'] as String?;
    final avatarUrl = body['avatarUrl'] as String?;
    final newPassword = body['newPassword'] as String?;

    String? newHash;
    if (newPassword != null && newPassword.trim().isNotEmpty) {
      newHash = passwordHasher.hashPassword(newPassword.trim());
    }

    final updated = await repository.updateUserProfile(
      userId: claims.userId,
      fullName: fullName,
      phone: phone,
      avatarUrl: avatarUrl,
      passwordHash: newHash,
    );

    if (updated == null) return _unauthorizedResponse();
    return _jsonResponse(200, <String, Object?>{
      'user': updated.toSafeJson(),
    });
  }

  /// Lista los trabajadores de la UDI activos y aprobados junto con su carga de tickets.
  Future<Response> _handleListWorkers(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final workers = await repository.listUsersByRole(UserRoles.trabajadorUdi);
    return _jsonResponse(200, <String, Object?>{
      'workers': workers.map((w) => w.toSafeJson()).toList(),
    });
  }

  /// Lista las solicitudes de `trabajador_udi` con correo verificado pendientes de aprobación (solo `jefe_udi`).
  Future<Response> _handleListPendingWorkers(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede consultar las solicitudes pendientes de trabajadores.',
      );
    }

    final pending = await repository.listPendingWorkerApprovals();
    return _jsonResponse(200, <String, Object?>{
      'pendingWorkers': pending.map((w) => w.toSafeJson()).toList(),
    });
  }

  /// Aprueba la cuenta de un trabajador de la UDI verificado y le notifica por correo (solo `jefe_udi`).
  Future<Response> _handleApproveWorker(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede aprobar cuentas de trabajadores de la UDI.',
      );
    }

    final target = await repository.findUserById(id);
    if (target == null || target.role != UserRoles.trabajadorUdi) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Trabajador no encontrado',
        'message': 'No se encontró la solicitud del trabajador especificado.',
      });
    }

    if (!target.emailVerified) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'EMAIL_NOT_VERIFIED',
        'message':
            'El trabajador aún no ha verificado su correo electrónico; solo se pueden aprobar cuentas verificadas.',
      });
    }

    final approved = await repository.approveWorker(id);
    if (approved == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'No fue posible aprobar la solicitud',
      });
    }

    final notified =
        await mailtrapService.sendWorkerApprovedEmail(worker: approved);

    return _jsonResponse(200, <String, Object?>{
      'user': approved.toSafeJson(),
      'mailtrapNotified': notified,
      'message':
          'Trabajador ${approved.fullName} aprobado correctamente. Ya puede iniciar sesión.',
    });
  }

  /// Rechaza y elimina una solicitud pendiente de `trabajador_udi` (solo `jefe_udi`).
  Future<Response> _handleRejectWorker(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede rechazar solicitudes de trabajadores de la UDI.',
      );
    }

    final target = await repository.findUserById(id);
    if (target == null ||
        target.role != UserRoles.trabajadorUdi ||
        target.isApproved) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Solicitud pendiente no encontrada',
        'message':
            'Solo se pueden rechazar solicitudes pendientes de Trabajador UDI.',
      });
    }

    final deleted = await repository.deleteUser(id);
    return _jsonResponse(200, <String, Object?>{
      'rejected': deleted,
      'userId': id,
      'message': 'Solicitud de ${target.fullName} rechazada y eliminada.',
    });
  }

  /// Lista los alumnos de servicio social activos, con filtro de búsqueda opcional (`q`).
  Future<Response> _handleListSocialService(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final q = request.url.queryParameters['q']?.trim().toLowerCase() ?? '';
    var students = await repository.listUsersByRole(UserRoles.servicioSocial);
    if (q.isNotEmpty) {
      students = students
          .where(
            (s) =>
                s.fullName.toLowerCase().contains(q) ||
                s.identifier.toLowerCase().contains(q) ||
                s.email.toLowerCase().contains(q),
          )
          .toList();
    }
    return _jsonResponse(200, <String, Object?>{
      'socialServiceStudents': students.map((s) => s.toSafeJson()).toList(),
    });
  }

  /// Lista los tickets visibles según el rol del solicitante y filtros opcionales.
  Future<Response> _handleListTickets(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final params = request.url.queryParameters;
    final tickets = await repository.listTickets(
      requesterId: claims.userId,
      requesterRole: claims.role,
      statusFilter: params['status'],
      typeFilter: params['type'],
      searchQuery: params['q'],
    );

    return _jsonResponse(200, <String, Object?>{
      'tickets': tickets.map((t) => t.toJson()).toList(),
    });
  }

  /// Obtiene el detalle de un ticket específico por su identificador.
  Future<Response> _handleGetTicketById(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final ticket = await repository.findTicketById(id);
    if (ticket == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado',
        'message': 'El reporte solicitado no existe.',
      });
    }
    return _jsonResponse(200, <String, Object?>{'ticket': ticket.toJson()});
  }

  /// Crea un nuevo reporte de incidencia o solicitud de correo institucional
  /// y envía los correos de acuse de recibo al alumno y al Jefe de la UDI.
  Future<Response> _handleCreateTicket(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final creator = await repository.findUserById(claims.userId);
    if (creator == null) return _unauthorizedResponse();

    final body = await _readJsonBody(request);
    final type = (body['type'] as String? ?? '').trim();

    if (!TicketTypes.all.contains(type)) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Tipo de reporte inválido',
        'message':
            'Los alumnos solo pueden levantar reportes de "mal_funcionamiento" o "perdida_correo".',
      });
    }

    String title;
    String description;
    String? laboratory;
    String? equipmentCode;
    String? problemPhotoBase64;

    if (type == TicketTypes.perdidaCorreo) {
      // Para pérdida o solicitud de correo se estandarizan título y descripción con la boleta del alumno.
      title = 'Solicitud de Correo Institucional (@alumno.ipn.mx)';
      description =
          'Solicitud de recuperación/asignación de correo institucional para el alumno ${creator.fullName} (Boleta: ${creator.identifier}).';
    } else {
      // Para mal funcionamiento se exige descripción, se verifica duplicado activo por equipo/lab y la foto es opcional.
      description = (body['description'] as String? ?? '').trim();
      if (description.isEmpty) {
        return _jsonResponse(400, <String, Object?>{
          'error': 'Descripción requerida',
          'message':
              'Para reportar mal funcionamiento del equipo debes incluir una descripción del problema.',
        });
      }
      title = (body['title'] as String? ?? '').trim().isNotEmpty
          ? (body['title'] as String).trim()
          : 'Falla de equipo de cómputo';
      laboratory = (body['laboratory'] as String?)?.trim();
      equipmentCode = (body['equipmentCode'] as String?)?.trim();
      problemPhotoBase64 = body['problemPhotoBase64'] as String?;

      if (laboratory != null &&
          laboratory.isNotEmpty &&
          equipmentCode != null &&
          equipmentCode.isNotEmpty) {
        final duplicate = await repository.findActiveDuplicateTicket(
          laboratory: laboratory,
          equipmentCode: equipmentCode,
        );
        if (duplicate != null) {
          return _jsonResponse(409, <String, Object?>{
            'error': 'Reporte duplicado detectado',
            'message':
                'Ya existe un reporte activo (${duplicate.folio}) para $equipmentCode en $laboratory.',
            'duplicateTicket': duplicate.toJson(),
          });
        }
      }
    }

    final clientTempId = body['clientTempId'] as String?;
    final createdOffline = body['createdOffline'] as bool? ?? false;

    final ticket = await repository.createTicket(
      type: type,
      title: title,
      description: description,
      creator: creator,
      clientTempId: clientTempId,
      laboratory: laboratory,
      equipmentCode: equipmentCode,
      problemPhotoBase64: problemPhotoBase64,
      createdOffline: createdOffline,
    );

    final jefeEmail =
        await repository.getPrimaryJefeEmail(config.jefeUdiEmail);
    final notifiedRecipients = await mailtrapService.sendReportCreatedEmails(
      ticket: ticket,
      jefeEmailOverride: jefeEmail,
    );

    return _jsonResponse(201, <String, Object?>{
      'ticket': ticket.toJson(),
      'mailtrapNotified': notifiedRecipients,
    });
  }

  /// Sincroniza en lote los reportes generados sin conexión garantizando idempotencia por `clientTempId`.
  Future<Response> _handleBatchSyncOfflineTickets(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final creator = await repository.findUserById(claims.userId);
    if (creator == null) return _unauthorizedResponse();

    final body = await _readJsonBody(request);
    final reports = (body['reports'] as List<dynamic>? ?? <dynamic>[])
        .cast<Map<String, dynamic>>();

    final syncedTickets = <Map<String, Object?>>[];
    final jefeEmail =
        await repository.getPrimaryJefeEmail(config.jefeUdiEmail);

    for (final item in reports) {
      final type =
          (item['type'] as String? ?? TicketTypes.malFuncionamiento).trim();
      if (!TicketTypes.all.contains(type)) continue;

      final clientTempId = item['clientTempId'] as String?;
      if (clientTempId != null && clientTempId.isNotEmpty) {
        final alreadySynced =
            await repository.findTicketByClientTempId(clientTempId);
        if (alreadySynced != null) {
          syncedTickets.add(alreadySynced.toJson());
          continue;
        }
      }

      final isCorreo = type == TicketTypes.perdidaCorreo;
      final title = isCorreo
          ? 'Solicitud de Correo Institucional (@alumno.ipn.mx)'
          : ((item['title'] as String?)?.trim().isNotEmpty == true
              ? (item['title'] as String).trim()
              : 'Falla de equipo de cómputo');
      final description = isCorreo
          ? 'Solicitud de correo institucional para ${creator.fullName} (Boleta: ${creator.identifier}).'
          : (item['description'] as String? ?? 'Reporte generado sin conexión')
              .trim();

      final ticket = await repository.createTicket(
        type: type,
        title: title,
        description: description,
        creator: creator,
        clientTempId: clientTempId,
        laboratory: item['laboratory'] as String?,
        equipmentCode: item['equipmentCode'] as String?,
        problemPhotoBase64: item['problemPhotoBase64'] as String?,
        createdOffline: true,
      );

      await mailtrapService.sendReportCreatedEmails(
        ticket: ticket,
        jefeEmailOverride: jefeEmail,
      );

      syncedTickets.add(ticket.toJson());
    }

    return _jsonResponse(200, <String, Object?>{
      'syncedCount': syncedTickets.length,
      'tickets': syncedTickets,
    });
  }

  /// Actualiza los detalles editables de un ticket (restringido al autor si el rol es `alumno`).
  Future<Response> _handleUpdateTicket(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final existing = await repository.findTicketById(id);
    if (existing == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado',
      });
    }

    if (claims.role == UserRoles.alumno &&
        existing.createdById != claims.userId) {
      return _forbiddenResponse('No puedes editar el reporte de otro alumno.');
    }

    final body = await _readJsonBody(request);
    final updated = await repository.updateTicketDetails(
      ticketId: id,
      title: (body['title'] as String? ?? existing.title).trim(),
      description:
          (body['description'] as String? ?? existing.description).trim(),
      laboratory: body['laboratory'] as String? ?? existing.laboratory,
      equipmentCode:
          body['equipmentCode'] as String? ?? existing.equipmentCode,
      problemPhotoBase64:
          body['problemPhotoBase64'] as String? ?? existing.problemPhotoBase64,
    );

    return _jsonResponse(200, <String, Object?>{'ticket': updated?.toJson()});
  }

  /// Elimina un ticket (permitido únicamente para el `jefe_udi` o el autor del reporte).
  Future<Response> _handleDeleteTicket(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final existing = await repository.findTicketById(id);
    if (existing == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado',
      });
    }

    if (claims.role != UserRoles.jefeUdi &&
        existing.createdById != claims.userId) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI o el autor de un reporte abierto pueden eliminarlo.',
      );
    }

    await repository.deleteTicket(id);
    return _jsonResponse(200, <String, Object?>{
      'deleted': true,
      'ticketId': id,
    });
  }

  /// Asigna manualmente un ticket a un `trabajador_udi` específico (solo `jefe_udi`).
  Future<Response> _handleAssignWorker(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede asignar tickets a los trabajadores.',
      );
    }

    final body = await _readJsonBody(request);
    final workerId = (body['workerId'] as String? ?? '').trim();
    final worker = await repository.findUserById(workerId);

    if (worker == null || worker.role != UserRoles.trabajadorUdi) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Trabajador inválido',
        'message': 'Selecciona un trabajador activo de la UDI.',
      });
    }

    final updated = await repository.assignTicketToWorker(
      ticketId: id,
      worker: worker,
      actorUserId: claims.userId,
      actorName: claims.fullName,
    );

    if (updated == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'No se pudo asignar el ticket',
      });
    }

    return _jsonResponse(200, <String, Object?>{'ticket': updated.toJson()});
  }

  /// Asigna automáticamente un ticket abierto al `trabajador_udi` con menor carga activa (solo `jefe_udi`).
  Future<Response> _handleAutoAssignSingle(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede auto-asignar tickets a los elementos.',
      );
    }

    final updated = await repository.autoAssignTicketToLeastLoadedWorker(
      ticketId: id,
      actorUserId: claims.userId,
      actorName: claims.fullName,
    );

    if (updated == null) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'No se pudo auto-asignar',
        'message':
            'Verifica que el ticket esté abierto y existan trabajadores activos en la UDI.',
      });
    }

    return _jsonResponse(200, <String, Object?>{'ticket': updated.toJson()});
  }

  /// Distribuye automáticamente todos los tickets abiertos sin asignar entre trabajadores de la UDI (solo `jefe_udi`).
  Future<Response> _handleAutoAssignAll(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();
    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede distribuir tickets automáticamente a los elementos.',
      );
    }

    final assigned = await repository.autoAssignAllPendingTickets(
      actorUserId: claims.userId,
      actorName: claims.fullName,
    );

    return _jsonResponse(200, <String, Object?>{
      'assignedCount': assigned.length,
      'tickets': assigned.map((t) => t.toJson()).toList(),
    });
  }

  /// Asigna un ticket a un alumno de `servicio_social` (acción permitida para `trabajador_udi` o `jefe_udi`).
  Future<Response> _handleAssignSocialService(
    Request request,
    String id,
  ) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role != UserRoles.trabajadorUdi &&
        claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo los trabajadores de la UDI (o el Jefe) pueden asignar tickets a alumnos de servicio social.',
      );
    }

    final body = await _readJsonBody(request);
    final socialServiceId = (body['socialServiceId'] as String? ?? '').trim();
    final student = await repository.findUserById(socialServiceId);

    if (student == null || student.role != UserRoles.servicioSocial) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Alumno de servicio social inválido',
        'message': 'Selecciona un alumno activo de servicio social.',
      });
    }

    final updated = await repository.assignTicketToSocialService(
      ticketId: id,
      socialServiceStudent: student,
      actorUserId: claims.userId,
      actorName: claims.fullName,
    );

    if (updated == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado o ya cerrado',
      });
    }

    return _jsonResponse(200, <String, Object?>{'ticket': updated.toJson()});
  }

  /// Cierra un ticket exigiendo evidencia fotográfica y envía notificaciones de cierre a 3 destinatarios.
  Future<Response> _handleCloseTicket(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (!UserRoles.canCloseTickets(claims.role)) {
      return _forbiddenResponse(
        'Solo los trabajadores de la UDI, alumnos de servicio social y el Jefe de la UDI pueden cerrar reportes.',
      );
    }

    final closer = await repository.findUserById(claims.userId);
    if (closer == null) return _unauthorizedResponse();

    final body = await _readJsonBody(request);
    final resolutionPhotoBase64 =
        (body['resolutionPhotoBase64'] as String? ?? '').trim();
    final resolutionNotes = (body['resolutionNotes'] as String?)?.trim();

    if (resolutionPhotoBase64.isEmpty) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Evidencia fotográfica obligatoria',
        'message':
            'Para cerrar el reporte es obligatorio añadir una foto del trabajo terminado.',
      });
    }

    final closedTicket = await repository.closeTicket(
      ticketId: id,
      closer: closer,
      resolutionPhotoBase64: resolutionPhotoBase64,
      resolutionNotes: resolutionNotes,
    );

    if (closedTicket == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado',
      });
    }

    final jefeEmail =
        await repository.getPrimaryJefeEmail(config.jefeUdiEmail);
    final notifiedRecipients = await mailtrapService.sendReportClosedEmails(
      ticket: closedTicket,
      closerName: closer.fullName,
      closerEmail: closer.email,
      jefeEmailOverride: jefeEmail,
    );

    return _jsonResponse(200, <String, Object?>{
      'ticket': closedTicket.toJson(),
      'mailtrapNotified': notifiedRecipients,
    });
  }

  /// Tipos de eventos de correo que se transforman en notificaciones visibles dentro de la app.
  static const Set<String> _relevantPushEventTypes = <String>{
    'REPORT_CREATED',
    'REPORT_CLOSED',
    'SOCIAL_SERVICE_COMPLETED',
    'WORKER_APPROVAL_REQUESTED',
    'WORKER_APPROVED',
  };

  /// Formatea un registro de correo en título y cuerpo legibles para notificaciones de la app.
  ({String title, String body}) _formatPushNotification(EmailLogRecord log) {
    final cleanSubject = log.subject.replaceFirst('[UDI ESCOM] ', '').trim();
    switch (log.eventType) {
      case 'REPORT_CREATED':
        return (
          title: 'Nuevo reporte UDI ESCOM',
          body: cleanSubject,
        );
      case 'REPORT_CLOSED':
        return (
          title: 'Reporte cerrado con evidencia',
          body: cleanSubject,
        );
      case 'SOCIAL_SERVICE_COMPLETED':
        return (
          title: '¡480 horas de Servicio Social concluidas!',
          body: cleanSubject,
        );
      case 'WORKER_APPROVAL_REQUESTED':
        return (
          title: 'Trabajador UDI pendiente de aprobación',
          body: cleanSubject,
        );
      case 'WORKER_APPROVED':
        return (
          title: 'Cuenta de Trabajador UDI aprobada',
          body: cleanSubject,
        );
      default:
        return (
          title: 'Notificación UDI ESCOM',
          body: cleanSubject,
        );
    }
  }

  /// Lista hasta 30 notificaciones recientes derivadas de correos dirigidos al usuario autenticado.
  Future<Response> _handleListUserNotifications(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final userEmail = claims.email.trim().toLowerCase();
    final logs = await repository.listEmailLogs();

    final relevant = logs.where((log) {
      if (!_relevantPushEventTypes.contains(log.eventType)) {
        return false;
      }
      return log.recipients.any((r) => r.trim().toLowerCase() == userEmail);
    }).take(30).map((log) {
      final formatted = _formatPushNotification(log);
      return <String, Object?>{
        'id': log.id,
        'eventType': log.eventType,
        'ticketId': log.ticketId,
        'title': formatted.title,
        'body': formatted.body,
        'sentAt': log.sentAt.toUtc().toIso8601String(),
      };
    }).toList();

    return _jsonResponse(200, <String, Object?>{
      'notifications': relevant,
    });
  }

  /// Lista la bitácora reciente de correos enviados por el sistema para auditoría.
  Future<Response> _handleListEmailLogs(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final logs = await repository.listEmailLogs();
    return _jsonResponse(200, <String, Object?>{
      'emailLogs': logs.map((l) => l.toJson()).toList(),
    });
  }

  /// Permite al usuario autenticado eliminar su propia cuenta (bloqueado para `jefe_udi`).
  Future<Response> _handleDeleteOwnProfile(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role == UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'La cuenta del Jefe de la UDI solo puede administrarse directamente en la base de datos.',
      );
    }

    final deleted = await repository.deleteUser(claims.userId);
    return _jsonResponse(200, <String, Object?>{
      'deleted': deleted,
      'userId': claims.userId,
    });
  }

  /// Verifica si ya existe un ticket abierto para el mismo laboratorio y código de equipo.
  Future<Response> _handleCheckDuplicateTicket(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final lab = (request.url.queryParameters['laboratory'] ?? '').trim();
    final equip = (request.url.queryParameters['equipmentCode'] ?? '').trim();
    if (lab.isEmpty || equip.isEmpty) {
      return _jsonResponse(200, <String, Object?>{
        'isDuplicate': false,
        'duplicateTicket': null,
      });
    }

    final duplicate = await repository.findActiveDuplicateTicket(
      laboratory: lab,
      equipmentCode: equip,
    );

    return _jsonResponse(200, <String, Object?>{
      'isDuplicate': duplicate != null,
      'duplicateTicket': duplicate?.toJson(),
    });
  }

  /// Lista cuentas de `alumno` y `servicio_social` para gestión de roles por el Jefe de la UDI.
  Future<Response> _handleListStudentsAndSocialService(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final q = request.url.queryParameters['q'];
    final users =
        await repository.listStudentsAndSocialService(searchQuery: q);
    return _jsonResponse(200, <String, Object?>{
      'users': users.map((u) => u.toSafeJson()).toList(),
    });
  }

  /// Cambia el rol de un usuario entre `alumno` y `servicio_social` (solo `jefe_udi`).
  Future<Response> _handleChangeUserRole(Request request, String id) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede modificar el tipo de usuario de alumno a servicio social.',
      );
    }

    final body = await _readJsonBody(request);
    final newRole = (body['role'] as String? ?? '').trim();
    if (newRole != UserRoles.servicioSocial && newRole != UserRoles.alumno) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Rol destino inválido',
        'message': 'El rol debe ser "servicio_social" o "alumno".',
      });
    }

    final target = await repository.findUserById(id);
    if (target == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Usuario no encontrado',
      });
    }
    if (target.role == UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'La cuenta del Jefe de la UDI solo puede modificarse directamente en la base de datos.',
      );
    }

    final updated = await repository.changeUserRole(
      targetUserId: id,
      newRole: newRole,
    );

    if (updated == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Usuario no encontrado',
      });
    }

    return _jsonResponse(200, <String, Object?>{
      'user': updated.toSafeJson(),
    });
  }

  /// Registra una solicitud de apoyo en un ticket activo y cambia su estado a `en_proceso`.
  Future<Response> _handleRequestHelpOnTicket(
    Request request,
    String id,
  ) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final requester = await repository.findUserById(claims.userId);
    if (requester == null) return _unauthorizedResponse();

    final body = await _readJsonBody(request);
    final notes = (body['notes'] as String? ?? '').trim();
    if (notes.isEmpty) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Motivo requerido',
        'message': 'Describe el apoyo requerido para resolver el ticket.',
      });
    }

    final updated = await repository.requestHelpOnTicket(
      ticketId: id,
      requester: requester,
      notes: notes,
    );

    if (updated == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Ticket no encontrado o ya cerrado',
      });
    }

    return _jsonResponse(200, <String, Object?>{
      'ticket': updated.toJson(),
    });
  }

  /// Determina si el usuario autenticado es el `jefe_udi` o el único `trabajador_udi` designado para registrar horas.
  Future<bool> _isAuthorizedHoursRegistrar(JwtClaims claims) async {
    if (claims.role == UserRoles.jefeUdi) return true;
    if (claims.role != UserRoles.trabajadorUdi) return false;
    final alert = await repository.getSystemAlert();
    return alert.designatedHoursWorkerId == claims.userId;
  }

  /// Consulta quién es el trabajador designado para registrar horas de servicio social y si el usuario actual tiene permiso.
  Future<Response> _handleGetHoursRegistrar(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final alert = await repository.getSystemAlert();
    return _jsonResponse(200, <String, Object?>{
      'designatedHoursWorkerId': alert.designatedHoursWorkerId,
      'designatedHoursWorkerName': alert.designatedHoursWorkerName,
      'canCurrentUserRegister': await _isAuthorizedHoursRegistrar(claims),
    });
  }

  /// Designa o cambia al `trabajador_udi` autorizado para registrar horas de servicio social (solo `jefe_udi`).
  Future<Response> _handleSetHoursRegistrar(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI puede seleccionar o cambiar qué trabajador registra horas.',
      );
    }

    final body = await _readJsonBody(request);
    final workerId = (body['workerId'] as String? ?? '').trim();
    final worker = await repository.findUserById(workerId);
    if (worker == null || worker.role != UserRoles.trabajadorUdi) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Trabajador inválido',
        'message': 'Selecciona un trabajador activo de la UDI.',
      });
    }

    final updatedAlert = await repository.setDesignatedHoursWorker(
      worker: worker,
      updatedByUserId: claims.userId,
    );

    return _jsonResponse(200, <String, Object?>{
      'systemAlert': updatedAlert.toJson(),
      'designatedHoursWorkerId': updatedAlert.designatedHoursWorkerId,
      'designatedHoursWorkerName': updatedAlert.designatedHoursWorkerName,
    });
  }

  /// Lista los registros de horas de servicio social: cada alumno ve solo los suyos; el Jefe y el registrador designado ven el resumen global.
  Future<Response> _handleListSocialServiceHours(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final alert = await repository.getSystemAlert();
    final canManageAll = await _isAuthorizedHoursRegistrar(claims);

    if (claims.role == UserRoles.servicioSocial) {
      final records = await repository.listSocialServiceHours(
        studentId: claims.userId,
      );
      final totalHours =
          records.fold<double>(0.0, (sum, item) => sum + item.hours);
      return _jsonResponse(200, <String, Object?>{
        'totalHours': double.parse(totalHours.toStringAsFixed(2)),
        'targetHours': EscomCatalog.targetSocialServiceHours,
        'designatedHoursWorkerId': alert.designatedHoursWorkerId,
        'designatedHoursWorkerName': alert.designatedHoursWorkerName,
        'hours': records.map((r) => r.toJson()).toList(),
      });
    }

    if (!canManageAll) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI y el trabajador designado (${alert.designatedHoursWorkerName ?? "N/D"}) pueden consultar y registrar las horas de todos los servicios.',
      );
    }

    final queryStudentId = request.url.queryParameters['studentId'];
    final allRecords = await repository.listSocialServiceHours();
    final filteredRecords =
        (queryStudentId != null && queryStudentId.trim().isNotEmpty)
            ? allRecords.where((r) => r.studentId == queryStudentId).toList()
            : allRecords;

    final socialStudents =
        await repository.listUsersByRole(UserRoles.servicioSocial);
    final studentsSummary = socialStudents.map((s) {
      final studentEntries =
          allRecords.where((r) => r.studentId == s.id).toList();
      final sum = studentEntries.fold<double>(0.0, (acc, r) => acc + r.hours);
      final total = double.parse(sum.toStringAsFixed(2));
      final remaining = double.parse(
        (EscomCatalog.targetSocialServiceHours - total)
            .clamp(0.0, EscomCatalog.targetSocialServiceHours)
            .toStringAsFixed(2),
      );
      return <String, Object?>{
        'studentId': s.id,
        'fullName': s.fullName,
        'identifier': s.identifier,
        'email': s.email,
        'totalHours': total,
        'remainingHours': remaining,
        'isCompleted': total >= EscomCatalog.targetSocialServiceHours,
        'recordsCount': studentEntries.length,
      };
    }).toList();

    final totalHours =
        filteredRecords.fold<double>(0.0, (sum, item) => sum + item.hours);

    return _jsonResponse(200, <String, Object?>{
      'totalHours': double.parse(totalHours.toStringAsFixed(2)),
      'targetHours': EscomCatalog.targetSocialServiceHours,
      'designatedHoursWorkerId': alert.designatedHoursWorkerId,
      'designatedHoursWorkerName': alert.designatedHoursWorkerName,
      'studentsSummary': studentsSummary,
      'hours': filteredRecords.map((r) => r.toJson()).toList(),
    });
  }

  /// Registra un nuevo turno de horas de servicio social y notifica por correo si el alumno alcanza las 480 horas.
  Future<Response> _handleRecordSocialServiceHours(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (!await _isAuthorizedHoursRegistrar(claims)) {
      final alert = await repository.getSystemAlert();
      return _forbiddenResponse(
        'Solo el Jefe de la UDI y el trabajador designado (${alert.designatedHoursWorkerName ?? "N/D"}) pueden registrar horas de servicio social.',
      );
    }

    final recorder = await repository.findUserById(claims.userId);
    if (recorder == null) return _unauthorizedResponse();

    final body = await _readJsonBody(request);
    final studentId = (body['studentId'] as String? ?? '').trim();
    final checkInRaw = body['checkIn'] as String?;
    final checkOutRaw = body['checkOut'] as String?;
    final activityDescription =
        (body['activityDescription'] as String? ?? '').trim();

    if (studentId.isEmpty || checkInRaw == null || checkOutRaw == null) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Datos incompletos',
        'message':
            'Selecciona al alumno e ingresa la fecha y hora de entrada y de salida.',
      });
    }

    final checkIn = DateTime.tryParse(checkInRaw);
    final checkOut = DateTime.tryParse(checkOutRaw);
    if (checkIn == null || checkOut == null || !checkOut.isAfter(checkIn)) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Horario inválido',
        'message':
            'La fecha y hora de salida debe ser posterior a la de entrada.',
      });
    }

    final student = await repository.findUserById(studentId);
    if (student == null || student.role != UserRoles.servicioSocial) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Alumno de servicio social no encontrado',
      });
    }

    final previousTotal = await repository.getStudentTotalHours(student.id);
    final created = await repository.recordSocialServiceHours(
      student: student,
      recorder: recorder,
      checkIn: checkIn,
      checkOut: checkOut,
      activityDescription: activityDescription,
    );
    final newTotal = await repository.getStudentTotalHours(student.id);

    var completionNotified = const <String>[];
    if (previousTotal < EscomCatalog.targetSocialServiceHours &&
        newTotal >= EscomCatalog.targetSocialServiceHours) {
      final jefeEmail =
          await repository.getPrimaryJefeEmail(config.jefeUdiEmail);
      completionNotified =
          await mailtrapService.sendSocialServiceHoursCompletedEmails(
        student: student,
        totalHours: newTotal,
        jefeEmailOverride: jefeEmail,
      );
    }

    return _jsonResponse(201, <String, Object?>{
      'hourRecord': created.toJson(),
      'studentTotalHours': newTotal,
      'hoursCompleted': newTotal >= EscomCatalog.targetSocialServiceHours,
      'completionNotified': completionNotified,
    });
  }

  /// Actualiza un registro de horas de servicio social y verifica si se cruza el umbral de 480 horas tras la edición.
  Future<Response> _handleUpdateSocialServiceHours(
    Request request,
    String id,
  ) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (!await _isAuthorizedHoursRegistrar(claims)) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI y el trabajador designado pueden editar horas de servicio social.',
      );
    }

    final body = await _readJsonBody(request);
    final checkInRaw = body['checkIn'] as String?;
    final checkOutRaw = body['checkOut'] as String?;
    final activityDescription =
        (body['activityDescription'] as String? ?? '').trim();

    if (checkInRaw == null || checkOutRaw == null) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Datos incompletos',
        'message': 'Ingresa la fecha y hora de entrada y de salida.',
      });
    }

    final checkIn = DateTime.tryParse(checkInRaw);
    final checkOut = DateTime.tryParse(checkOutRaw);
    if (checkIn == null || checkOut == null || !checkOut.isAfter(checkIn)) {
      return _jsonResponse(400, <String, Object?>{
        'error': 'Horario inválido',
        'message': 'La hora de salida debe ser posterior a la hora de entrada.',
      });
    }

    // Obtiene el alumno del registro antes de actualizar para verificar si cruza las 480 horas.
    final existingAll = await repository.listSocialServiceHours();
    SocialServiceHourRecord? target;
    for (final item in existingAll) {
      if (item.id == id) {
        target = item;
        break;
      }
    }
    if (target == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Registro de horas no encontrado',
      });
    }

    final previousTotal =
        await repository.getStudentTotalHours(target.studentId);

    final updated = await repository.updateSocialServiceHourRecord(
      recordId: id,
      checkIn: checkIn,
      checkOut: checkOut,
      updatedByName: claims.fullName,
      activityDescription: activityDescription,
    );
    if (updated == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Registro de horas no encontrado',
      });
    }

    final newTotal = await repository.getStudentTotalHours(updated.studentId);
    var completionNotified = const <String>[];
    if (previousTotal < EscomCatalog.targetSocialServiceHours &&
        newTotal >= EscomCatalog.targetSocialServiceHours) {
      final student = await repository.findUserById(updated.studentId);
      if (student != null) {
        final jefeEmail =
            await repository.getPrimaryJefeEmail(config.jefeUdiEmail);
        completionNotified =
            await mailtrapService.sendSocialServiceHoursCompletedEmails(
          student: student,
          totalHours: newTotal,
          jefeEmailOverride: jefeEmail,
        );
      }
    }

    return _jsonResponse(200, <String, Object?>{
      'hourRecord': updated.toJson(),
      'studentTotalHours': newTotal,
      'hoursCompleted': newTotal >= EscomCatalog.targetSocialServiceHours,
      'completionNotified': completionNotified,
    });
  }

  /// Elimina un registro de horas de servicio social y devuelve el total recalculado del alumno.
  Future<Response> _handleDeleteSocialServiceHours(
    Request request,
    String id,
  ) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (!await _isAuthorizedHoursRegistrar(claims)) {
      return _forbiddenResponse(
        'Solo el Jefe de la UDI y el trabajador designado pueden eliminar registros de horas.',
      );
    }

    final deleted = await repository.deleteSocialServiceHourRecord(id);
    if (deleted == null) {
      return _jsonResponse(404, <String, Object?>{
        'error': 'Registro de horas no encontrado',
      });
    }

    final newTotal = await repository.getStudentTotalHours(deleted.studentId);
    return _jsonResponse(200, <String, Object?>{
      'deleted': true,
      'id': id,
      'studentTotalHours': newTotal,
    });
  }

  /// Devuelve la fecha local actual formateada como `YYYY-MM-DD`.
  static String _todayDateString() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// Consulta el catálogo de laboratorios, bloques horarios ESCOM y su ocupación para la fecha indicada.
  Future<Response> _handleGetLaboratoryOccupancy(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    final dateParam = (request.url.queryParameters['date'] ?? '').trim();
    final recordDate = dateParam.isNotEmpty ? dateParam : _todayDateString();
    final slots = await repository.listLaboratoryOccupancyForDate(recordDate);

    return _jsonResponse(200, <String, Object?>{
      'date': recordDate,
      'laboratories': EscomCatalog.laboratories,
      'escomHourSlots': EscomCatalog.escomHourSlots,
      'slots': slots.map((s) => s.toJson()).toList(),
    });
  }

  /// Actualiza el estado dicotómico (ocupado o libre) de un laboratorio en una fecha y bloque horario (solo personal UDI).
  Future<Response> _handleSetLaboratoryOccupancy(Request request) async {
    final claims = _authenticate(request);
    if (claims == null) return _unauthorizedResponse();

    if (claims.role != UserRoles.trabajadorUdi &&
        claims.role != UserRoles.jefeUdi) {
      return _forbiddenResponse(
        'Solo el personal de la UDI puede registrar la ocupación dicotómica de laboratorios.',
      );
    }

    final body = await _readJsonBody(request);
    final labCode = (body['labCode'] as String? ?? '').trim();
    final dateParam = (body['date'] as String? ?? '').trim();
    final recordDate = dateParam.isNotEmpty ? dateParam : _todayDateString();
    final hourSlot = (body['hourSlot'] as String? ?? '').trim();
    final isOccupied = body['isOccupied'] as bool? ?? false;

    final updated = await repository.setLaboratorySlotOccupancy(
      labCode: labCode,
      recordDate: recordDate,
      hourSlot: hourSlot,
      isOccupied: isOccupied,
      updatedByName: claims.fullName,
    );

    return _jsonResponse(200, <String, Object?>{
      'slot': updated.toJson(),
    });
  }

  /// Extrae y valida el token Bearer JWT del encabezado `Authorization` de la petición.
  JwtClaims? _authenticate(Request request) {
    final authHeader = request.headers['authorization'] ??
        request.headers['Authorization'] ??
        '';
    if (!authHeader.startsWith('Bearer ')) {
      return null;
    }
    final token = authHeader.substring('Bearer '.length).trim();
    return jwtService.verifyToken(token);
  }

  /// Lee y decodifica el cuerpo JSON de la petición, devolviendo un mapa vacío si no hay contenido.
  Future<Map<String, dynamic>> _readJsonBody(Request request) async {
    final raw = await request.readAsString();
    if (raw.trim().isEmpty) return <String, dynamic>{};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Construye una respuesta HTTP 401 para sesiones inválidas o expiradas.
  Response _unauthorizedResponse() => _jsonResponse(401, <String, Object?>{
        'error': 'No autorizado',
        'message': 'Tu sesión ha expirado o el token JWT no es válido.',
      });

  /// Construye una respuesta HTTP 403 con el motivo de restricción de acceso.
  Response _forbiddenResponse(String message) =>
      _jsonResponse(403, <String, Object?>{
        'error': 'Acceso denegado',
        'message': message,
      });

  /// Construye una respuesta HTTP con cuerpo codificado en JSON UTF-8.
  Response _jsonResponse(int statusCode, Map<String, Object?> body) {
    return Response(
      statusCode,
      body: jsonEncode(body),
      headers: const <String, String>{
        'Content-Type': 'application/json; charset=utf-8',
      },
    );
  }
}
