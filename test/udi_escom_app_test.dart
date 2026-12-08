import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:udi_escom_mobile/data/repositories/auth_repository.dart';
import 'package:udi_escom_mobile/data/repositories/ticket_repository.dart';
import 'package:udi_escom_mobile/data/services/api_client_service.dart';
import 'package:udi_escom_mobile/data/services/connectivity_sync_service.dart';
import 'package:udi_escom_mobile/data/services/hardware_photo_service.dart';
import 'package:udi_escom_mobile/data/services/local_database_service.dart';
import 'package:udi_escom_mobile/data/services/local_notification_service.dart';
import 'package:udi_escom_mobile/data/services/secure_storage_service.dart';
import 'package:udi_escom_mobile/domain/models/ticket_model.dart';
import 'package:udi_escom_mobile/domain/models/udi_operations_models.dart';
import 'package:udi_escom_mobile/domain/models/user_model.dart';
import 'package:udi_escom_mobile/main.dart';
import 'package:udi_escom_mobile/ui/core/widgets/pocket_udi_widgets.dart';
import 'package:udi_escom_mobile/ui/features/auth/view_models/auth_view_model.dart';
import 'package:udi_escom_mobile/ui/features/dashboard/view_models/tickets_view_model.dart';

class _InstantOfflineHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw const SocketException('Unit test fast local mirror fallback');
  }
}

void main() {
  late SecureStorageService secureStorage;
  late LocalDatabaseService localDatabase;
  late ConnectivitySyncService connectivityService;
  late LocalNotificationService notificationService;
  late ApiClientService apiClient;
  late AuthRepository authRepository;
  late TicketRepository ticketRepository;
  late AuthViewModel authViewModel;
  late TicketsViewModel ticketsViewModel;

  setUp(() async {
    secureStorage = SecureStorageService();
    localDatabase = LocalDatabaseService();
    connectivityService = ConnectivitySyncService();
    notificationService = LocalNotificationService();
    apiClient = ApiClientService(
      secureStorage: secureStorage,
      httpClient: _InstantOfflineHttpClient(),
    );
    authRepository = AuthRepository(
      apiClient: apiClient,
      secureStorage: secureStorage,
    );
    ticketRepository = TicketRepository(
      apiClient: apiClient,
      localDatabase: localDatabase,
      connectivityService: connectivityService,
      notificationService: notificationService,
    );
    authViewModel = AuthViewModel(authRepository: authRepository);
    ticketsViewModel = TicketsViewModel(
      ticketRepository: ticketRepository,
      connectivityService: connectivityService,
    );
  });

  group('UDI ESCOM Mobile MVVM & Reglas de Negocio (DAMN-20271)', () {
    test('Inicio de sesión seguro con verificación BCrypt por rol', () async {
      final ok = await authViewModel.login(
        emailOrIdentifier: 'galvandiazmarin@gmail.com',
        password: 'EscomUdi2027!',
      );
      expect(ok, isTrue);
      expect(authViewModel.currentUser?.role, equals(UserRole.jefeUdi));
      expect(
        authViewModel.currentUser?.fullName,
        equals('José Fausto Romero Lujambio'),
      );
    });

    test(
      'Catálogo oficial ESCOM (12 labs, 37 PCs + Proyector + A/C) y bloqueo de duplicados activos',
      () async {
        expect(EscomCatalog.laboratoryLabels.length, equals(12));
        expect(EscomCatalog.pcsPerLaboratory, equals(37));
        expect(EscomCatalog.pcCode(37), equals('PC-37'));
        expect(EscomCatalog.escomHourSlots.length, equals(9));

        await authViewModel.login(
          emailOrIdentifier: 'aramirez2405@alumno.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final student = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(student);

        // Levantar reporte para Proyector en 2104: Laboratorio de sistemas 1
        final firstOk = await ticketsViewModel.createReport(
          creator: student,
          type: TicketType.malFuncionamiento,
          title: 'Proyector sin señal HDMI',
          description: 'El proyector parpadea al conectar laptop.',
          laboratory: '2104: Laboratorio de sistemas 1',
          equipmentCode: 'Proyector',
          problemPhotoBase64: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ',
        );
        expect(firstOk, isTrue);

        // Detectar duplicado activo
        final dup = await ticketsViewModel.checkActiveDuplicate(
          laboratory: '2104: Laboratorio de sistemas 1',
          equipmentCode: 'Proyector',
        );
        expect(dup, isNotNull);
        expect(dup!.status.isClosed, isFalse);

        // Intentar levantar otro reporte para el mismo Proyector en 2104 -> Bloqueado
        final secondOk = await ticketsViewModel.createReport(
          creator: student,
          type: TicketType.malFuncionamiento,
          title: 'Reporte duplicado de proyector',
          description: 'Sigue sin encender.',
          laboratory: '2104: Laboratorio de sistemas 1',
          equipmentCode: 'Proyector',
          problemPhotoBase64: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ',
        );
        expect(secondOk, isFalse);
        expect(
          ticketsViewModel.errorMessage,
          contains('Ya existe un reporte activo'),
        );
      },
    );

    test(
      'Persistencia local sin internet (SQLite) y subida automática al reconectar + Mailtrap',
      () async {
        await authViewModel.login(
          emailOrIdentifier: 'aramirez2405@alumno.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final student = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(student);

        await ticketsViewModel.toggleSimulatedOfflineMode(true);
        expect(ticketsViewModel.isOnline, isFalse);

        final saved = await ticketsViewModel.createReport(
          creator: student,
          type: TicketType.malFuncionamiento,
          title: 'Falla en A/C de 4012',
          description: 'El aire acondicionado gotea.',
          laboratory: '4012: Laboratorio de IA 1',
          equipmentCode: 'A/C',
          problemPhotoBase64: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ',
        );
        expect(saved, isTrue);
        expect(ticketsViewModel.pendingOfflineReports.length, equals(1));

        await ticketsViewModel.toggleSimulatedOfflineMode(false);
        expect(ticketsViewModel.isOnline, isTrue);
        expect(ticketsViewModel.pendingOfflineReports, isEmpty);
      },
    );

    test(
      'Falla General en Internet, búsqueda por nombre de alumnos y ocupación dicotómica por Hora ESCOM',
      () async {
        await authViewModel.login(
          emailOrIdentifier: 'galvandiazmarin@gmail.com',
          password: 'EscomUdi2027!',
        );
        final jefe = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(jefe);

        final initialRegistrar =
            ticketsViewModel.systemAlert.designatedHoursWorkerId;
        await ticketsViewModel.toggleGlobalInternetOutage(
          jefeUser: jefe,
          active: true,
        );
        expect(ticketsViewModel.systemAlert.internetOutageActive, isTrue);
        expect(
          ticketsViewModel.systemAlert.designatedHoursWorkerId,
          equals(initialRegistrar),
        );

        // Búsqueda de alumnos y servicio social por nombre para el Jefe
        ticketsViewModel.setStudentNameSearchQuery('Diego');
        expect(
          ticketsViewModel.allStudentAndSocialServiceUsers.every(
            (u) => u.fullName.toLowerCase().contains('diego'),
          ),
          isTrue,
        );
        expect(ticketsViewModel.filteredSocialServiceStudents, isNotEmpty);
        ticketsViewModel.setStudentNameSearchQuery('');

        // Tabla diaria dicotómica (12 laboratorios x 9 Horas ESCOM = 108 bloques)
        expect(ticketsViewModel.labOccupancySlots.length, equals(108));
        final slotOk = await ticketsViewModel.setLaboratorySlotOccupancy(
          labCode: '3012',
          hourSlot: '10:30 - 12:00',
          isOccupied: true,
          updatedByName: jefe.fullName,
        );
        expect(slotOk, isTrue);
        expect(
          ticketsViewModel.isLabSlotOccupied('3012', '10:30 - 12:00'),
          isTrue,
        );
      },
    );

    test(
      'Horas de Servicio Social: Encargado único designado por Jefe, cálculo Entrada/Salida, Editar, Eliminar y correo al cumplir 480h',
      () async {
        // 1. Jefe verifica y cambia qué trabajador registra las horas
        await authViewModel.login(
          emailOrIdentifier: 'galvandiazmarin@gmail.com',
          password: 'EscomUdi2027!',
        );
        final jefe = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(jefe);

        final laura = ticketsViewModel.workers.firstWhere(
          (w) => w.email == 'laura.udi@escom.ipn.mx',
        );
        final carlos = ticketsViewModel.workers.firstWhere(
          (w) => w.email == 'carlos.udi@escom.ipn.mx',
        );

        // Inicialmente Carlos es el encargado y Laura NO puede gestionar horas
        expect(ticketsViewModel.canUserManageSocialServiceHours(carlos), isTrue);
        expect(ticketsViewModel.canUserManageSocialServiceHours(laura), isFalse);

        // Jefe cambia encargado a Laura
        final changedOk = await ticketsViewModel.setDesignatedHoursWorker(
          worker: laura,
          jefeUser: jefe,
        );
        expect(changedOk, isTrue);
        expect(ticketsViewModel.canUserManageSocialServiceHours(laura), isTrue);
        expect(
          ticketsViewModel.canUserManageSocialServiceHours(carlos),
          isFalse,
        );

        // 2. Laura inicia sesión y registra entrada/salida, edita, elimina y alcanza 480h
        await authViewModel.login(
          emailOrIdentifier: 'laura.udi@escom.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final activeLaura = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(activeLaura);

        final ssStudent = ticketsViewModel.socialServiceStudents.first;
        final checkIn = DateTime(2026, 12, 6, 8, 0);
        final checkOut = DateTime(2026, 12, 6, 12, 30); // 4.5 horas

        final recOk = await ticketsViewModel.recordHoursForSocialService(
          student: ssStudent,
          recorder: activeLaura,
          checkIn: checkIn,
          checkOut: checkOut,
          activityDescription: 'Mantenimiento en 1104',
        );
        expect(recOk, isTrue);

        final studentEntries = ticketsViewModel.hoursForStudent(ssStudent.id);
        expect(studentEntries, isNotEmpty);
        final latest = studentEntries.first;
        expect(latest.hours, closeTo(4.5, 0.01));

        // Editar hora de salida a 14:00 (6.0 horas)
        final editOk = await ticketsViewModel.updateSocialServiceHourEntry(
          recordId: latest.id,
          actor: activeLaura,
          checkIn: checkIn,
          checkOut: DateTime(2026, 12, 6, 14, 0),
          activityDescription: 'Mantenimiento extendido en 1104',
        );
        expect(editOk, isTrue);
        expect(
          ticketsViewModel
              .hoursForStudent(ssStudent.id)
              .firstWhere((e) => e.id == latest.id)
              .hours,
          closeTo(6.0, 0.01),
        );

        // Eliminar ese registro
        final delOk = await ticketsViewModel.deleteSocialServiceHourEntry(
          recordId: latest.id,
          actor: activeLaura,
        );
        expect(delOk, isTrue);

        // Registrar jornadas válidas (<= 24h por día) hasta alcanzar 480h y verificar correo a Jefe + Alumno
        final logsBefore = ticketsViewModel.mailtrapLogs.length;
        var completeOk = false;
        for (var day = 1; day <= 20; day++) {
          completeOk = await ticketsViewModel.recordHoursForSocialService(
            student: ssStudent,
            recorder: activeLaura,
            checkIn: DateTime(2026, 1, day, 7, 0),
            checkOut: DateTime(2026, 1, day + 1, 7, 0), // 24h exactas
            activityDescription: 'Jornada acumulada día $day',
          );
          expect(completeOk, isTrue);
          if ((ticketsViewModel.lastFeedbackMessage ?? '')
              .contains('completó sus 480 hrs')) {
            break;
          }
        }
        expect(
          ticketsViewModel.lastFeedbackMessage,
          contains('completó sus 480 hrs'),
        );
        expect(ticketsViewModel.mailtrapLogs.length, greaterThan(logsBefore));

        // 3. Alumno de Servicio Social consulta sus horas y solicita ayuda UDI
        await authViewModel.login(
          emailOrIdentifier: ssStudent.email,
          password: 'EscomUdi2027!',
        );
        final activeSs = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(activeSs);
        expect(
          ticketsViewModel.totalSocialServiceHours,
          greaterThanOrEqualTo(480.0),
        );

        final helpOk = await ticketsViewModel.requestHelpFromUdi(
          ticketId: 'tkt_seed_1',
          requester: activeSs,
          notes: 'Necesito apoyo para revisar el rack del 1104.',
        );
        expect(helpOk, isTrue);
      },
    );

    test(
      'Producción: Jefe UDI sin registro (solo BD), verificación de correo por código y aprobación de Trabajador UDI por el Jefe',
      () async {
        // 1. El Jefe de la UDI no puede registrarse en la aplicación
        final blockedJefe = await authViewModel.requestRegistration(
          identifier: 'EMP-UDI-900',
          fullName: 'Intento Jefe',
          email: 'intento.jefe@escom.ipn.mx',
          password: 'Password123!',
          role: UserRole.jefeUdi,
        );
        expect(blockedJefe.sent, isFalse);

        // 2. Registro de Alumno ESCOM con código de verificación
        final regAlumno = await authViewModel.requestRegistration(
          identifier: '2025630777',
          fullName: 'Sofía Mendoza',
          email: 'smendoza2507@alumno.ipn.mx',
          password: 'Password123!',
          role: UserRole.alumno,
        );
        expect(regAlumno.sent, isTrue);
        expect(regAlumno.requiresJefeApproval, isFalse);

        // No puede iniciar sesión antes de verificar el correo
        final unverifiedLogin = await authViewModel.login(
          emailOrIdentifier: 'smendoza2507@alumno.ipn.mx',
          password: 'Password123!',
        );
        expect(unverifiedLogin, isFalse);
        expect(
          authViewModel.pendingVerificationEmail,
          equals('smendoza2507@alumno.ipn.mx'),
        );

        final alumnoCode = apiClient
            .debugVerificationCodeForEmail('smendoza2507@alumno.ipn.mx');
        expect(alumnoCode, isNotNull);

        final verifiedAlumno = await authViewModel.verifyEmailCode(
          email: 'smendoza2507@alumno.ipn.mx',
          code: alumnoCode!,
        );
        expect(verifiedAlumno.verified, isTrue);
        expect(verifiedAlumno.pendingApproval, isFalse);
        expect(authViewModel.currentUser?.email, 'smendoza2507@alumno.ipn.mx');
        await authViewModel.logout();

        // 3. Registro de Trabajador UDI: verifica correo y después requiere aprobación del Jefe
        final regWorker = await authViewModel.requestRegistration(
          identifier: 'EMP-UDI-303',
          fullName: 'Ing. Ricardo Vega',
          email: 'rvega.udi@escom.ipn.mx',
          password: 'Password123!',
          role: UserRole.trabajadorUdi,
        );
        expect(regWorker.sent, isTrue);
        expect(regWorker.requiresJefeApproval, isTrue);

        // Antes de verificar el correo, el Jefe aún no lo ve en solicitudes pendientes
        await authViewModel.login(
          emailOrIdentifier: 'galvandiazmarin@gmail.com',
          password: 'EscomUdi2027!',
        );
        await ticketsViewModel.loadDashboardForUser(authViewModel.currentUser!);
        expect(ticketsViewModel.pendingWorkerApprovals, isEmpty);
        await authViewModel.logout();

        // Trabajador verifica su código de correo
        final workerCode =
            apiClient.debugVerificationCodeForEmail('rvega.udi@escom.ipn.mx');
        expect(workerCode, isNotNull);
        final verifiedWorker = await authViewModel.verifyEmailCode(
          email: 'rvega.udi@escom.ipn.mx',
          code: workerCode!,
        );
        expect(verifiedWorker.verified, isTrue);
        expect(verifiedWorker.pendingApproval, isTrue);
        expect(authViewModel.isAuthenticated, isFalse);

        // Sigue sin poder iniciar sesión hasta que el Jefe lo apruebe
        final pendingWorkerLogin = await authViewModel.login(
          emailOrIdentifier: 'rvega.udi@escom.ipn.mx',
          password: 'Password123!',
        );
        expect(pendingWorkerLogin, isFalse);
        expect(authViewModel.errorMessage, contains('pendiente de aprobación'));

        // Jefe inicia sesión, ve al trabajador verificado y lo aprueba
        await authViewModel.login(
          emailOrIdentifier: 'galvandiazmarin@gmail.com',
          password: 'EscomUdi2027!',
        );
        await ticketsViewModel.loadDashboardForUser(authViewModel.currentUser!);
        expect(ticketsViewModel.pendingWorkerApprovals.length, equals(1));
        final pendingWorker = ticketsViewModel.pendingWorkerApprovals.first;
        expect(pendingWorker.email, equals('rvega.udi@escom.ipn.mx'));

        final approvedOk = await ticketsViewModel
            .approveWorkerRegistration(pendingWorker.id);
        expect(approvedOk, isTrue);
        expect(ticketsViewModel.pendingWorkerApprovals, isEmpty);
        await authViewModel.logout();

        // Ahora el trabajador aprobado inicia sesión sin problema
        final approvedWorkerLogin = await authViewModel.login(
          emailOrIdentifier: 'rvega.udi@escom.ipn.mx',
          password: 'Password123!',
        );
        expect(approvedWorkerLogin, isTrue);
        expect(
          authViewModel.currentUser?.role,
          equals(UserRole.trabajadorUdi),
        );
      },
    );

    test(
      'Recuperación de contraseña (código + nueva clave) y filtrado de notificaciones relevantes',
      () async {
        // 1. Solicitar código de recuperación y cambiar contraseña
        final sent = await authViewModel.sendPasswordReset(
          'aramirez2405@alumno.ipn.mx',
        );
        expect(sent, isTrue);

        final resetCode =
            apiClient.debugResetCodeForEmail('aramirez2405@alumno.ipn.mx');
        expect(resetCode, isNotNull);

        final badReset = await authViewModel.confirmPasswordReset(
          email: 'aramirez2405@alumno.ipn.mx',
          code: '000000',
          newPassword: 'NuevaClaveSegura#2027',
        );
        expect(badReset, isFalse);

        final okReset = await authViewModel.confirmPasswordReset(
          email: 'aramirez2405@alumno.ipn.mx',
          code: resetCode!,
          newPassword: 'NuevaClaveSegura#2027',
        );
        expect(okReset, isTrue);

        // Inicia sesión con la nueva contraseña
        final loginNew = await authViewModel.login(
          emailOrIdentifier: 'aramirez2405@alumno.ipn.mx',
          password: 'NuevaClaveSegura#2027',
        );
        expect(loginNew, isTrue);

        // 2. Notificaciones relevantes: incluye REPORT_CREATED, excluye EMAIL_VERIFICATION / PASSWORD_RESET
        final alumno = authViewModel.currentUser!;
        await ticketsViewModel.createReport(
          creator: alumno,
          type: TicketType.perdidaCorreo,
          title: 'Correo',
          description: 'Solicitud de correo',
        );

        final relevantForAlumno = await apiClient.fetchRelevantNotifications(
          userEmail: alumno.email,
        );
        expect(
          relevantForAlumno.any((n) => n.eventType == 'REPORT_CREATED'),
          isTrue,
        );
        expect(
          relevantForAlumno.any(
            (n) =>
                n.eventType == 'EMAIL_VERIFICATION' ||
                n.eventType == 'PASSWORD_RESET',
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      'Pocket UDI UI: contenido principal visible arriba y barra flotante anclada abajo en los 4 roles',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          UdiEscomApp(
            authViewModel: authViewModel,
            ticketsViewModel: ticketsViewModel,
            photoService: HardwarePhotoService(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Pantalla 01 · Acceso visible y limpia para producción (sin botones de roles demo ni credenciales precargadas)
        expect(find.text('UDI / ESCOM'), findsOneWidget);
        expect(find.text('Iniciar sesión'), findsOneWidget);
        expect(find.text('Roles demo'), findsNothing);
        expect(find.text('aramirez2405@alumno.ipn.mx'), findsNothing);

        final testUsers = <String>[
          'aramirez2405@alumno.ipn.mx',
          'galvandiazmarin@gmail.com',
          'carlos.udi@escom.ipn.mx',
          'dhernandez2201@alumno.ipn.mx',
        ];

        for (final email in testUsers) {
          await tester.runAsync(() async {
            await authViewModel.login(
              emailOrIdentifier: email,
              password: 'EscomUdi2027!',
            );
            await ticketsViewModel.loadDashboardForUser(
              authViewModel.currentUser!,
            );
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          final navFinder = find.byType(PocketFloatingNavBar);
          final heroFinder = find.byType(PocketHeroBannerCard);
          expect(navFinder, findsOneWidget);
          expect(heroFinder, findsOneWidget);

          final navRect = tester.getRect(navFinder);
          final heroRect = tester.getRect(heroFinder);

          // La barra inferior debe ser compacta (~90px) y estar anclada abajo (bottom == 892)
          expect(navRect.height, lessThanOrEqualTo(120));
          expect(navRect.bottom, closeTo(892.0, 1.0));
          expect(navRect.top, greaterThan(750.0));

          // El contenido principal (Hero Card + métricas) debe ser visible arriba
          expect(heroRect.height, greaterThan(200.0));
          expect(heroRect.bottom, lessThan(navRect.top));

          // Navegar por las 4 pestañas de la barra inferior sin desbordamientos
          final navBarWidget =
              tester.widget<PocketFloatingNavBar>(navFinder);
          for (var tabIdx = 1; tabIdx < navBarWidget.items.length; tabIdx++) {
            navBarWidget.onSelectIndex(tabIdx);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            final tabNavRect =
                tester.getRect(find.byType(PocketFloatingNavBar));
            expect(tabNavRect.height, lessThanOrEqualTo(120));
            expect(tabNavRect.bottom, closeTo(892.0, 1.0));
          }
          navBarWidget.onSelectIndex(0);
          await tester.pump();
        }
      },
    );
  });
}
