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
            'jefe.udi@escom.ipn.mx',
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
        final jefeToken = await loginAs('jefe.udi@escom.ipn.mx');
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
            'jefe.udi@escom.ipn.mx',
            'aramirez2405@alumno.ipn.mx',
          ]),
        );
      },
    );

    test(
      'Jefe UDI activa botón de Falla General en Internet y todos los alumnos pueden consultarla',
      () async {
        final jefeToken = await loginAs('jefe.udi@escom.ipn.mx');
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
      'Nuevas funciones: Jefe cambia Alumno a Servicio Social, Trabajador registra horas y laboratorios ocupados, Servicio Social solicita ayuda y Alumno elimina su perfil',
      () async {
        final jefeToken = await loginAs('jefe.udi@escom.ipn.mx');
        final trabajadorToken = await loginAs('carlos.udi@escom.ipn.mx');
        final ssToken = await loginAs('dhernandez2201@alumno.ipn.mx');

        // 1. Jefe modifica el tipo de usuario de un alumno a servicio social y viceversa
        final roleChangeRes = await sendJson(
          'PUT',
          '/api/v1/users/usr_alum_1/role',
          token: jefeToken,
          body: <String, Object?>{'role': UserRoles.servicioSocial},
        );
        expect(roleChangeRes['statusCode'], equals(200));
        expect(
          ((roleChangeRes['data'] as Map<String, dynamic>)['user']
              as Map<String, dynamic>)['role'],
          equals(UserRoles.servicioSocial),
        );

        // Regresarlo a alumno para continuar pruebas
        await sendJson(
          'PUT',
          '/api/v1/users/usr_alum_1/role',
          token: jefeToken,
          body: <String, Object?>{'role': UserRoles.alumno},
        );

        // 2. Trabajador registra horas de alumno de servicio social
        final addHoursRes = await sendJson(
          'POST',
          '/api/v1/social-service/hours',
          token: trabajadorToken,
          body: <String, Object?>{
            'studentId': 'usr_ss_1',
            'hours': 4.5,
            'activityDescription':
                'Soporte técnico y cableado estructurado en Lab 3.',
          },
        );
        expect(addHoursRes['statusCode'], equals(201));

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
        expect(totalHours, greaterThanOrEqualTo(8.5));

        // 4. Trabajador registra laboratorio ocupado
        final updateLabRes = await sendJson(
          'PUT',
          '/api/v1/laboratories/lab_2',
          token: trabajadorToken,
          body: <String, Object?>{
            'isOccupied': true,
            'occupiedByGroup': '3CM1',
            'subjectOrReason': 'Redes de Computadoras',
          },
        );
        expect(updateLabRes['statusCode'], equals(200));
        expect(
          ((updateLabRes['data'] as Map<String, dynamic>)['laboratory']
              as Map<String, dynamic>)['isOccupied'],
          isTrue,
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
        expect(
          ((helpRes['data'] as Map<String, dynamic>)['ticket']
              as Map<String, dynamic>)['helpRequested'],
          isTrue,
        );

        // 6. Alumno puede eliminar su propio perfil
        final alumnoToken = await loginAs('aramirez2405@alumno.ipn.mx');
        final deleteProfileRes = await sendJson(
          'DELETE',
          '/api/v1/auth/profile',
          token: alumnoToken,
        );
        expect(deleteProfileRes['statusCode'], equals(200));
        expect(
          (deleteProfileRes['data'] as Map<String, dynamic>)['deleted'],
          isTrue,
        );
      },
    );
  });
}
