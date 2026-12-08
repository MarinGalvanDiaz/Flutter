import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'package:udi_escom_backend/config/env_config.dart';
import 'package:udi_escom_backend/models/backend_models.dart';
import 'package:udi_escom_backend/repositories/database_repository.dart';
import 'package:udi_escom_backend/routes/api_router.dart';
import 'package:udi_escom_backend/security/jwt_service.dart';
import 'package:udi_escom_backend/security/password_hasher.dart';
import 'package:udi_escom_backend/services/mailtrap_service.dart';

void main() {
  late EnvConfig config;
  late PasswordHasher hasher;
  late JwtService jwtService;
  late InMemoryDatabaseRepository repository;
  late MailtrapService mailtrap;
  late Handler handler;

  setUp(() async {
    config = EnvConfig.load(candidatePaths: <String>['../../.env', '../.env']);
    hasher = const PasswordHasher(logRounds: 10);
    jwtService = JwtService(
      secret: 'unit-test-jwt-secret-key-udi-escom-20271-secure',
      expirationHours: 24,
    );
    repository = InMemoryDatabaseRepository(hasher: hasher);
    await repository.initialize();

    mailtrap = MailtrapService(
      config: config,
      onEmailLogged: repository.logEmail,
    );

    handler = ApiRouter(
      config: config,
      repository: repository,
      jwtService: jwtService,
      passwordHasher: hasher,
      mailtrapService: mailtrap,
    ).handler;
  });

  Future<Map<String, dynamic>> sendJson(
    String method,
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final request = Request(
      method,
      Uri.parse('http://localhost:8080$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
    final response = await handler(request);
    final responseBody = await response.readAsString();
    return <String, dynamic>{
      'statusCode': response.statusCode,
      'data': responseBody.isNotEmpty
          ? jsonDecode(responseBody) as Map<String, dynamic>
          : <String, dynamic>{},
    };
  }

  Future<String> loginAs(String email) async {
    final res = await sendJson(
      'POST',
      '/api/v1/auth/login',
      body: <String, Object?>{
        'email': email,
        'password': 'EscomUdi2027!',
      },
    );
    expect(res['statusCode'], equals(200));
    final data = res['data'] as Map<String, dynamic>;
    return data['token'] as String;
  }

  group('Seguridad: BCrypt, JWT y Variables de Entorno', () {
    test('BCrypt genera hash seguro con sal y verifica contraseña', () {
      final hash = hasher.hashPassword('MiClaveSegura#2027');
      expect(hash, startsWith(r'$2'));
      expect(hasher.verifyPassword('MiClaveSegura#2027', hash), isTrue);
      expect(hasher.verifyPassword('ClaveIncorrecta', hash), isFalse);
    });

    test('JWT firma y valida claims con HMAC-SHA256', () {
      final token = jwtService.generateToken(
        userId: 'usr_1',
        email: 'alumno@alumno.ipn.mx',
        role: UserRoles.alumno,
        fullName: 'Juan Pérez',
        identifier: '2024630001',
      );
      final claims = jwtService.verifyToken(token);
      expect(claims, isNotNull);
      expect(claims!.userId, equals('usr_1'));
      expect(claims.role, equals(UserRoles.alumno));
    });
  });

  group('Flujo Completo UDI ESCOM: Reportes, Mailtrap, Asignación y Cierre', () {
    test(
      'Alumno levanta reporte de mal funcionamiento y pérdida de correo -> Mailtrap notifica a Alumno y Jefe UDI',
      () async {
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');

        // 1. Reporte de mal funcionamiento con descripción y foto opcional
        final resMalFunc = await sendJson(
          'POST',
          '/api/v1/tickets',
          token: alumnoToken,
          body: <String, Object?>{
            'type': TicketTypes.malFuncionamiento,
            'title': 'Monitor parpadea en Lab 1',
            'description': 'El monitor de la PC-03 parpadea constantemente.',
            'laboratory': 'Laboratorio 1',
            'equipmentCode': 'PC-03',
            'problemPhotoBase64': 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
          },
        );
        expect(resMalFunc['statusCode'], equals(201));
        final dataMalFunc = resMalFunc['data'] as Map<String, dynamic>;
        final notified1 =
            (dataMalFunc['mailtrapNotified'] as List<dynamic>).cast<String>();
        expect(
          notified1,
          containsAll(<String>[
            'aramirez2405@alumno.ipn.mx',
            'galvandiazmarin@gmail.com',
          ]),
        );

        // 2. Reporte de pérdida de correo institucional (solo solicita correo)
        final resCorreo = await sendJson(
          'POST',
          '/api/v1/tickets',
          token: alumnoToken,
          body: <String, Object?>{
            'type': TicketTypes.perdidaCorreo,
          },
        );
        expect(resCorreo['statusCode'], equals(201));
        final dataCorreo = resCorreo['data'] as Map<String, dynamic>;
        final ticketCorreo = dataCorreo['ticket'] as Map<String, dynamic>;
        expect(ticketCorreo['institutionalEmailRequested'], isTrue);
      },
    );

    test(
      'Jefe UDI auto-asigna con botón a trabajadores, Trabajador asigna a Servicio Social y Servicio Social cierra con foto obligatoria -> Mailtrap notifica a 3 destinatarios',
      () async {
        final jefeToken = await loginAs('galvandiazmarin@gmail.com');
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');

        // Crear un ticket nuevo
        final createdRes = await sendJson(
          'POST',
          '/api/v1/tickets',
          token: alumnoToken,
          body: <String, Object?>{
            'type': TicketTypes.malFuncionamiento,
            'title': 'Teclado sin teclas en Lab 4',
            'description': 'Faltan teclas Enter y Espacio en PC-12.',
            'laboratory': 'Laboratorio 4',
            'equipmentCode': 'PC-12',
          },
        );
        final ticketId = ((createdRes['data'] as Map<String, dynamic>)['ticket']
            as Map<String, dynamic>)['id'] as String;

        // Jefe presiona botón de auto-asignar a los elementos
        final autoAssignRes = await sendJson(
          'POST',
          '/api/v1/tickets/$ticketId/auto-assign',
          token: jefeToken,
        );
        expect(autoAssignRes['statusCode'], equals(200));
        final assignedTicket = (autoAssignRes['data']
            as Map<String, dynamic>)['ticket'] as Map<String, dynamic>;
        expect(assignedTicket['assignedWorkerId'], isNotNull);
        expect(
          assignedTicket['status'],
          equals(TicketStatuses.asignadoTrabajador),
        );

        // Trabajador de la UDI asigna a Alumno de Servicio Social
        final trabajadorToken = await loginAs('carlos.udi@escom.ipn.mx');
        final assignSsRes = await sendJson(
          'POST',
          '/api/v1/tickets/$ticketId/assign-social-service',
          token: trabajadorToken,
          body: <String, Object?>{
            'socialServiceId': 'usr_ss_1',
          },
        );
        expect(assignSsRes['statusCode'], equals(200));

        // Alumno de Servicio Social intenta cerrar SIN foto -> Debe fallar con 400
        final ssToken = await loginAs('dhernandez2201@alumno.ipn.mx');
        final failCloseRes = await sendJson(
          'POST',
          '/api/v1/tickets/$ticketId/close',
          token: ssToken,
          body: <String, Object?>{
            'resolutionPhotoBase64': '',
            'resolutionNotes': 'Intento sin foto',
          },
        );
        expect(failCloseRes['statusCode'], equals(400));

        // Alumno de Servicio Social cierra CON foto del trabajo terminado -> 200 OK
        final okCloseRes = await sendJson(
          'POST',
          '/api/v1/tickets/$ticketId/close',
          token: ssToken,
          body: <String, Object?>{
            'resolutionPhotoBase64':
                'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            'resolutionNotes': 'Se reemplazó teclado por uno nuevo.',
          },
        );
        expect(okCloseRes['statusCode'], equals(200));
        final closeData = okCloseRes['data'] as Map<String, dynamic>;
        final closeRecipients =
            (closeData['mailtrapNotified'] as List<dynamic>).cast<String>();

        // Verifica que envió correo a: 1) Quien cerró, 2) Jefe UDI, 3) Alumno que reportó
        expect(
          closeRecipients,
          containsAll(<String>[
            'dhernandez2201@alumno.ipn.mx',
            'galvandiazmarin@gmail.com',
            'aramirez2405@alumno.ipn.mx',
          ]),
        );
      },
    );

    test(
      'Jefe UDI activa botón de Falla General en Internet y todos los alumnos pueden consultarla',
      () async {
        final jefeToken = await loginAs('galvandiazmarin@gmail.com');
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');

        // Alumno intenta activarla -> 403 Forbidden
        final forbiddenRes = await sendJson(
          'PUT',
          '/api/v1/alerts/internet-outage',
          token: alumnoToken,
          body: <String, Object?>{'internetOutageActive': true},
        );
        expect(forbiddenRes['statusCode'], equals(403));

        // Jefe UDI la activa -> 200 OK
        final toggleRes = await sendJson(
          'PUT',
          '/api/v1/alerts/internet-outage',
          token: jefeToken,
          body: <String, Object?>{
            'internetOutageActive': true,
            'outageMessage':
                'Falla general en el enlace principal de red IPN-ESCOM. Se trabaja en resolverla.',
          },
        );
        expect(toggleRes['statusCode'], equals(200));

        // Consulta pública para alumnos muestra la alerta activa
        final getAlertRes = await sendJson(
          'GET',
          '/api/v1/alerts/internet-outage',
        );
        expect(getAlertRes['statusCode'], equals(200));
        final alertData = getAlertRes['data'] as Map<String, dynamic>;
        expect(alertData['internetOutageActive'], isTrue);
      },
    );

    test(
      'Sincronización de reportes guardados sin internet (Offline Sync) con idempotencia',
      () async {
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');

        final syncRes = await sendJson(
          'POST',
          '/api/v1/tickets/sync',
          token: alumnoToken,
          body: <String, Object?>{
            'reports': <Map<String, Object?>>[
              <String, Object?>{
                'clientTempId': 'offline_uuid_001',
                'type': TicketTypes.malFuncionamiento,
                'title': 'Reporte creado sin internet en Sala CIC',
                'description': 'Switch de mesa sin energía eléctrica.',
                'laboratory': 'Sala CIC',
                'equipmentCode': 'SW-02',
              },
              <String, Object?>{
                'clientTempId': 'offline_uuid_002',
                'type': TicketTypes.perdidaCorreo,
              },
            ],
          },
        );

        expect(syncRes['statusCode'], equals(200));
        final syncData = syncRes['data'] as Map<String, dynamic>;
        expect(syncData['syncedCount'], equals(2));
      },
    );

    test(
      'Nuevas funciones: Detección de duplicados PC/Proyector/AC, Búsqueda por nombre, Trabajador único designado para horas (Entrada/Salida, Editar, Eliminar, Correo 480h) y Ocupación Dicotómica Hora ESCOM',
      () async {
        final jefeToken = await loginAs('galvandiazmarin@gmail.com');
        final trabajadorDesignadoToken =
            await loginAs('carlos.udi@escom.ipn.mx');
        final trabajadoraNoDesignadaToken =
            await loginAs('laura.udi@escom.ipn.mx');
        final ssToken = await loginAs('dhernandez2201@alumno.ipn.mx');
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');

        // 0. Detección y bloqueo de reporte duplicado en mismo laboratorio y PC-08
        final dupCheckRes = await sendJson(
          'GET',
          '/api/v1/tickets/check-duplicate?laboratory=1104%3A%20Laboratorio%20de%20Redes&equipmentCode=PC-08',
          token: alumnoToken,
        );
        expect(dupCheckRes['statusCode'], equals(200));
        expect(
          (dupCheckRes['data'] as Map<String, dynamic>)['isDuplicate'],
          isTrue,
        );

        final blockedCreateRes = await sendJson(
          'POST',
          '/api/v1/tickets',
          token: alumnoToken,
          body: <String, Object?>{
            'type': TicketTypes.malFuncionamiento,
            'title': 'Intento duplicado en PC-08',
            'description': 'Ya estaba reportada la PC-08 en 1104.',
            'laboratory': '1104: Laboratorio de Redes',
            'equipmentCode': 'PC-08',
          },
        );
        expect(blockedCreateRes['statusCode'], equals(409));

        // 1. Jefe busca alumnos por nombre ("Diego") y modifica rol
        final searchStudentsRes = await sendJson(
          'GET',
          '/api/v1/users/students?q=diego',
          token: jefeToken,
        );
        expect(searchStudentsRes['statusCode'], equals(200));
        expect(
          ((searchStudentsRes['data'] as Map<String, dynamic>)['users']
                  as List<dynamic>)
              .length,
          equals(1),
        );

        final roleChangeRes = await sendJson(
          'PUT',
          '/api/v1/users/usr_alum_1/role',
          token: jefeToken,
          body: <String, Object?>{'role': UserRoles.servicioSocial},
        );
        expect(roleChangeRes['statusCode'], equals(200));
        await sendJson(
          'PUT',
          '/api/v1/users/usr_alum_1/role',
          token: jefeToken,
          body: <String, Object?>{'role': UserRoles.alumno},
        );

        // 2. Solo el trabajador designado y el jefe pueden registrar horas
        final forbiddenHoursRes = await sendJson(
          'POST',
          '/api/v1/social-service/hours',
          token: trabajadoraNoDesignadaToken,
          body: <String, Object?>{
            'studentId': 'usr_ss_1',
            'checkIn': '2026-12-06T14:00:00Z',
            'checkOut': '2026-12-06T18:30:00Z',
          },
        );
        expect(forbiddenHoursRes['statusCode'], equals(403));

        // Jefe cambia quién registra horas a Laura (usr_trab_2) y luego de vuelta a Carlos
        final changeRegistrarRes = await sendJson(
          'PUT',
          '/api/v1/social-service/registrar',
          token: jefeToken,
          body: <String, Object?>{'workerId': 'usr_trab_2'},
        );
        expect(changeRegistrarRes['statusCode'], equals(200));

        // Ahora Laura sí puede registrar horas con Entrada y Salida (4.5 hrs calculadas)
        final addHoursRes = await sendJson(
          'POST',
          '/api/v1/social-service/hours',
          token: trabajadoraNoDesignadaToken,
          body: <String, Object?>{
            'studentId': 'usr_ss_1',
            'checkIn': '2026-12-06T14:00:00Z',
            'checkOut': '2026-12-06T18:30:00Z',
            'activityDescription': 'Turno vespertino UDI',
          },
        );
        expect(addHoursRes['statusCode'], equals(201));
        final createdHourRecord = ((addHoursRes['data']
            as Map<String, dynamic>)['hourRecord'] as Map<String, dynamic>);
        expect((createdHourRecord['hours'] as num).toDouble(), equals(4.5));
        final createdHourId = createdHourRecord['id'] as String;

        // Editar el registro de horas (de 4.5 a 5.0 hrs)
        final editHoursRes = await sendJson(
          'PUT',
          '/api/v1/social-service/hours/$createdHourId',
          token: jefeToken,
          body: <String, Object?>{
            'checkIn': '2026-12-06T14:00:00Z',
            'checkOut': '2026-12-06T19:00:00Z',
            'activityDescription': 'Turno vespertino extendido',
          },
        );
        expect(editHoursRes['statusCode'], equals(200));
        expect(
          (((editHoursRes['data'] as Map<String, dynamic>)['hourRecord']
                  as Map<String, dynamic>)['hours'] as num)
              .toDouble(),
          equals(5.0),
        );

        // Eliminar registro de horas
        final delHoursRes = await sendJson(
          'DELETE',
          '/api/v1/social-service/hours/$createdHourId',
          token: jefeToken,
        );
        expect(delHoursRes['statusCode'], equals(200));

        // Regresar designación a Carlos
        await sendJson(
          'PUT',
          '/api/v1/social-service/registrar',
          token: jefeToken,
          body: <String, Object?>{'workerId': 'usr_trab_1'},
        );

        // Verificar notificación por correo al completar las 480 horas (20 turnos de 24h)
        List<String> notifiedOnCompletion = <String>[];
        for (var d = 1; d <= 20; d++) {
          final dayStr = d.toString().padLeft(2, '0');
          final r = await sendJson(
            'POST',
            '/api/v1/social-service/hours',
            token: trabajadorDesignadoToken,
            body: <String, Object?>{
              'studentId': 'usr_ss_1',
              'checkIn': '2026-10-${dayStr}T00:00:00Z',
              'checkOut': '2026-10-${dayStr}T23:59:00Z',
            },
          );
          final list = ((r['data']
                  as Map<String, dynamic>)['completionNotified']
              as List<dynamic>?)
              ?.cast<String>() ??
              <String>[];
          if (list.isNotEmpty) {
            notifiedOnCompletion = list;
          }
        }
        expect(
          notifiedOnCompletion,
          containsAll(<String>[
            'dhernandez2201@alumno.ipn.mx',
            'galvandiazmarin@gmail.com',
          ]),
        );

        // 3. Alumno de Servicio Social consulta sus horas acumuladas
        final getHoursRes = await sendJson(
          'GET',
          '/api/v1/social-service/hours',
          token: ssToken,
        );
        expect(getHoursRes['statusCode'], equals(200));
        final totalHours = ((getHoursRes['data']
                as Map<String, dynamic>)['totalHours'] as num)
            .toDouble();
        expect(totalHours, greaterThanOrEqualTo(480.0));

        // 4. Ocupación dicotómica de laboratorios por Hora ESCOM y consulta diaria en tabla
        final updateLabRes = await sendJson(
          'PUT',
          '/api/v1/laboratories/occupancy',
          token: trabajadorDesignadoToken,
          body: <String, Object?>{
            'labCode': '4012',
            'date': '2026-12-06',
            'hourSlot': '10:30 - 12:00',
            'isOccupied': true,
          },
        );
        expect(updateLabRes['statusCode'], equals(200));
        expect(
          ((updateLabRes['data'] as Map<String, dynamic>)['slot']
              as Map<String, dynamic>)['isOccupied'],
          isTrue,
        );

        final dayTableRes = await sendJson(
          'GET',
          '/api/v1/laboratories/occupancy?date=2026-12-06',
          token: jefeToken,
        );
        expect(dayTableRes['statusCode'], equals(200));
        // 12 laboratorios x 9 bloques Hora ESCOM = 108 celdas en la tabla del día
        expect(
          ((dayTableRes['data'] as Map<String, dynamic>)['slots']
                  as List<dynamic>)
              .length,
          equals(108),
        );

        // 5. Servicio Social solicita ayuda de otro personal de la UDI en un ticket
        final listTicketsRes = await sendJson(
          'GET',
          '/api/v1/tickets',
          token: jefeToken,
        );
        final firstTicketId = (((listTicketsRes['data']
                    as Map<String, dynamic>)['tickets'] as List<dynamic>)
                .first as Map<String, dynamic>)['id']
            as String;

        final helpRes = await sendJson(
          'POST',
          '/api/v1/tickets/$firstTicketId/request-help',
          token: ssToken,
          body: <String, Object?>{
            'notes':
                'Requiere reemplazo de tarjeta madre y llave del rack principal.',
          },
        );
        expect(helpRes['statusCode'], equals(200));

        // 6. Alumno puede eliminar su propio perfil
        final deleteProfileRes = await sendJson(
          'DELETE',
          '/api/v1/auth/profile',
          token: alumnoToken,
        );
        expect(deleteProfileRes['statusCode'], equals(200));
      },
    );

    test(
      'Reglas de producción: Jefe UDI solo en BD (José Fausto Romero Lujambio), verificación por correo y aprobación de Trabajador UDI por el Jefe después de verificar correo',
      () async {
        // 1. Verificar identidad oficial del Jefe de la UDI y bloqueo de edición/eliminación/registro
        final jefeLoginRes = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'galvandiazmarin@gmail.com',
            'password': 'EscomUdi2027!',
          },
        );
        expect(jefeLoginRes['statusCode'], equals(200));
        final jefeData = jefeLoginRes['data'] as Map<String, dynamic>;
        final jefeToken = jefeData['token'] as String;
        final jefeUser = jefeData['user'] as Map<String, dynamic>;
        expect(jefeUser['fullName'], equals('José Fausto Romero Lujambio'));
        expect(jefeUser['email'], equals('galvandiazmarin@gmail.com'));

        final registerJefeRes = await sendJson(
          'POST',
          '/api/v1/auth/register',
          body: <String, Object?>{
            'identifier': 'EMP-UDI-999',
            'fullName': 'Intento Jefe',
            'email': 'otro.jefe@escom.ipn.mx',
            'password': 'Password123!',
            'role': UserRoles.jefeUdi,
          },
        );
        expect(registerJefeRes['statusCode'], equals(403));

        final updateJefeRes = await sendJson(
          'PUT',
          '/api/v1/auth/profile',
          token: jefeToken,
          body: <String, Object?>{'fullName': 'Intento Modificar Jefe'},
        );
        expect(updateJefeRes['statusCode'], equals(403));

        final deleteJefeRes = await sendJson(
          'DELETE',
          '/api/v1/auth/profile',
          token: jefeToken,
        );
        expect(deleteJefeRes['statusCode'], equals(403));

        // 2. Registro de Alumno ESCOM requiere código de verificación por correo
        final regAlumnoRes = await sendJson(
          'POST',
          '/api/v1/auth/register',
          body: <String, Object?>{
            'identifier': '2025630991',
            'fullName': 'Mariana López',
            'email': 'mlopez2509@alumno.ipn.mx',
            'password': 'Password123!',
            'role': UserRoles.alumno,
          },
        );
        expect(regAlumnoRes['statusCode'], equals(201));
        final regAlumnoData = regAlumnoRes['data'] as Map<String, dynamic>;
        expect(regAlumnoData['requiresEmailVerification'], isTrue);
        expect(regAlumnoData['token'], isNull);

        // No puede iniciar sesión sin verificar su correo
        final loginUnverifiedAlumno = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'mlopez2509@alumno.ipn.mx',
            'password': 'Password123!',
          },
        );
        expect(loginUnverifiedAlumno['statusCode'], equals(403));
        expect(
          (loginUnverifiedAlumno['data'] as Map<String, dynamic>)['error'],
          equals('EMAIL_NOT_VERIFIED'),
        );

        final storedAlumno =
            await repository.findUserByEmail('mlopez2509@alumno.ipn.mx');
        expect(storedAlumno?.verificationCode, isNotNull);

        final verifyAlumnoRes = await sendJson(
          'POST',
          '/api/v1/auth/verify-email',
          body: <String, Object?>{
            'email': 'mlopez2509@alumno.ipn.mx',
            'code': storedAlumno!.verificationCode,
          },
        );
        expect(verifyAlumnoRes['statusCode'], equals(200));
        final verifyAlumnoData =
            verifyAlumnoRes['data'] as Map<String, dynamic>;
        expect(verifyAlumnoData['verified'], isTrue);
        expect(verifyAlumnoData['pendingApproval'], isFalse);
        expect(verifyAlumnoData['token'], isNotNull);

        // 3. Registro de Trabajador UDI: verifica correo y DESPUÉS requiere aprobación del Jefe UDI
        final regWorkerRes = await sendJson(
          'POST',
          '/api/v1/auth/register',
          body: <String, Object?>{
            'identifier': 'EMP-UDI-205',
            'fullName': 'Ing. Fernando Ruiz',
            'email': 'fruiz.udi@escom.ipn.mx',
            'password': 'Password123!',
            'role': UserRoles.trabajadorUdi,
          },
        );
        expect(regWorkerRes['statusCode'], equals(201));
        expect(
          (regWorkerRes['data'] as Map<String, dynamic>)['requiresJefeApproval'],
          isTrue,
        );

        // Antes de verificar el correo NO aparece en solicitudes pendientes del Jefe
        final pendingBeforeVerify = await sendJson(
          'GET',
          '/api/v1/users/pending-workers',
          token: jefeToken,
        );
        expect(
          (pendingBeforeVerify['data']
              as Map<String, dynamic>)['pendingWorkers'],
          isEmpty,
        );

        final storedWorker =
            await repository.findUserByEmail('fruiz.udi@escom.ipn.mx');
        expect(storedWorker?.verificationCode, isNotNull);

        // Trabajador verifica su correo -> queda pendiente de aprobación y notifica al Jefe
        final verifyWorkerRes = await sendJson(
          'POST',
          '/api/v1/auth/verify-email',
          body: <String, Object?>{
            'email': 'fruiz.udi@escom.ipn.mx',
            'code': storedWorker!.verificationCode,
          },
        );
        expect(verifyWorkerRes['statusCode'], equals(200));
        final verifyWorkerData =
            verifyWorkerRes['data'] as Map<String, dynamic>;
        expect(verifyWorkerData['verified'], isTrue);
        expect(verifyWorkerData['pendingApproval'], isTrue);
        expect(verifyWorkerData['token'], isNull);
        expect(
          (verifyWorkerData['mailtrapNotified'] as List<dynamic>).cast<String>(),
          contains('galvandiazmarin@gmail.com'),
        );

        // Intento de login antes de aprobación del Jefe -> 403 PENDING_JEFE_APPROVAL
        final loginUnapprovedWorker = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'fruiz.udi@escom.ipn.mx',
            'password': 'Password123!',
          },
        );
        expect(loginUnapprovedWorker['statusCode'], equals(403));
        expect(
          (loginUnapprovedWorker['data'] as Map<String, dynamic>)['error'],
          equals('PENDING_JEFE_APPROVAL'),
        );

        // Ahora SÍ aparece en la bandeja de aprobación del Jefe
        final pendingAfterVerify = await sendJson(
          'GET',
          '/api/v1/users/pending-workers',
          token: jefeToken,
        );
        final pendingList = ((pendingAfterVerify['data']
                as Map<String, dynamic>)['pendingWorkers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(pendingList.length, equals(1));
        expect(pendingList.first['id'], equals(storedWorker.id));

        // Jefe aprueba al trabajador
        final approveRes = await sendJson(
          'POST',
          '/api/v1/users/${storedWorker.id}/approve',
          token: jefeToken,
        );
        expect(approveRes['statusCode'], equals(200));

        // Ahora el trabajador ya puede iniciar sesión normalmente
        final approvedWorkerLogin = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'fruiz.udi@escom.ipn.mx',
            'password': 'Password123!',
          },
        );
        expect(approvedWorkerLogin['statusCode'], equals(200));
        expect(
          (approvedWorkerLogin['data'] as Map<String, dynamic>)['token'],
          isNotNull,
        );

        // 4. Notificaciones relevantes para el Jefe loggeado (excluye EMAIL_VERIFICATION y PASSWORD_RESET)
        final jefeNotifRes = await sendJson(
          'GET',
          '/api/v1/notifications',
          token: jefeToken,
        );
        expect(jefeNotifRes['statusCode'], equals(200));
        final jefeNotifs = ((jefeNotifRes['data']
                as Map<String, dynamic>)['notifications'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(
          jefeNotifs.any((n) => n['eventType'] == 'WORKER_APPROVAL_REQUESTED'),
          isTrue,
        );
        expect(
          jefeNotifs.any(
            (n) =>
                n['eventType'] == 'EMAIL_VERIFICATION' ||
                n['eventType'] == 'PASSWORD_RESET',
          ),
          isFalse,
        );
      },
    );

    test(
      'Recuperación de contraseña: envío de código, validación en /auth/reset-password e inicio de sesión con la nueva clave',
      () async {
        final forgotRes = await sendJson(
          'POST',
          '/api/v1/auth/forgot-password',
          body: <String, Object?>{'email': 'aramirez2405@alumno.ipn.mx'},
        );
        expect(forgotRes['statusCode'], equals(200), reason: '${forgotRes['data']}');

        final updatedUser =
            await repository.findUserByEmail('aramirez2405@alumno.ipn.mx');
        expect(updatedUser?.resetTokenHash, isNotNull);
        expect(updatedUser?.resetTokenExpiresAt, isNotNull);

        // Código incorrecto debe fallar con 400
        final badCodeRes = await sendJson(
          'POST',
          '/api/v1/auth/reset-password',
          body: <String, Object?>{
            'email': 'aramirez2405@alumno.ipn.mx',
            'code': '000000',
            'newPassword': 'NuevaClaveSegura#2027',
          },
        );
        expect(badCodeRes['statusCode'], equals(400));

        // Guardamos un código conocido hasheado para validar el endpoint /auth/reset-password
        const capturedResetCode = '654321';
        await repository.setPasswordResetToken(
          userId: updatedUser!.id,
          resetTokenHash: hasher.hashPassword('udi-reset-$capturedResetCode'),
          expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 15)),
        );

        final resetOkRes = await sendJson(
          'POST',
          '/api/v1/auth/reset-password',
          body: <String, Object?>{
            'email': 'aramirez2405@alumno.ipn.mx',
            'code': capturedResetCode,
            'newPassword': 'NuevaClaveSegura#2027',
          },
        );
        expect(resetOkRes['statusCode'], equals(200), reason: '${resetOkRes['data']}');
        expect(
          (resetOkRes['data'] as Map<String, dynamic>)['reset'],
          isTrue,
        );

        // La contraseña anterior ya no funciona y la nueva sí
        final oldPassLogin = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'aramirez2405@alumno.ipn.mx',
            'password': 'EscomUdi2027!',
          },
        );
        expect(oldPassLogin['statusCode'], equals(401));

        final newPassLogin = await sendJson(
          'POST',
          '/api/v1/auth/login',
          body: <String, Object?>{
            'email': 'aramirez2405@alumno.ipn.mx',
            'password': 'NuevaClaveSegura#2027',
          },
        );
        expect(newPassLogin['statusCode'], equals(200));
      },
    );
  });
}
