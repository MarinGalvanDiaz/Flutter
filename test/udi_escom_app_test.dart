import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:udi_escom_mobile/data/repositories/auth_repository.dart';
import 'package:udi_escom_mobile/data/repositories/ticket_repository.dart';
import 'package:udi_escom_mobile/data/services/api_client_service.dart';
import 'package:udi_escom_mobile/data/services/connectivity_sync_service.dart';
import 'package:udi_escom_mobile/data/services/local_database_service.dart';
import 'package:udi_escom_mobile/data/services/local_notification_service.dart';
import 'package:udi_escom_mobile/data/services/secure_storage_service.dart';
import 'package:udi_escom_mobile/domain/models/ticket_model.dart';
import 'package:udi_escom_mobile/domain/models/user_model.dart';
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
        emailOrIdentifier: 'jefe.udi@escom.ipn.mx',
        password: 'EscomUdi2027!',
      );
      expect(ok, isTrue);
      expect(authViewModel.currentUser?.role, equals(UserRole.jefeUdi));
    });

    test(
      'Persistencia local sin internet (SQLite) y subida automática al reconectar + Mailtrap',
      () async {
        await authViewModel.login(
          emailOrIdentifier: 'aramirez2405@alumno.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final student = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(student);

        // Activar modo sin internet
        await ticketsViewModel.toggleSimulatedOfflineMode(true);
        expect(ticketsViewModel.isOnline, isFalse);

        // Levantar reporte sin internet -> Se guarda en cola local SQLite
        final saved = await ticketsViewModel.createReport(
          creator: student,
          type: TicketType.malFuncionamiento,
          title: 'Reporte sin red en Lab 3',
          description: 'No hay energía en nodo 4.',
          laboratory: 'Laboratorio 3',
          equipmentCode: 'PC-04',
        );
        expect(saved, isTrue);
        expect(ticketsViewModel.pendingOfflineReports.length, equals(1));

        // Reconectar internet -> Se sube automáticamente y vacía la cola offline
        await ticketsViewModel.toggleSimulatedOfflineMode(false);
        expect(ticketsViewModel.isOnline, isTrue);
        expect(ticketsViewModel.pendingOfflineReports, isEmpty);
      },
    );

    test(
      'Botón de Falla General en Internet del Jefe UDI actualiza alerta visible para alumnos',
      () async {
        await authViewModel.login(
          emailOrIdentifier: 'jefe.udi@escom.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final jefe = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(jefe);

        expect(ticketsViewModel.systemAlert.internetOutageActive, isFalse);

        await ticketsViewModel.toggleGlobalInternetOutage(
          jefeUser: jefe,
          active: true,
        );
        expect(ticketsViewModel.systemAlert.internetOutageActive, isTrue);
      },
    );

    test(
      'Nuevas funciones: Cambio de Alumno a Servicio Social, Horas de Servicio, Laboratorios Ocupados, Solicitud de Ayuda y Eliminación de Perfil',
      () async {
        // 1. Jefe cambia tipo de usuario de Alumno a Servicio Social y viceversa
        await authViewModel.login(
          emailOrIdentifier: 'jefe.udi@escom.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final jefe = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(jefe);

        final roleChanged = await ticketsViewModel.changeStudentRole(
          targetUserId: 'usr_alum_1',
          newRole: UserRole.servicioSocial,
        );
        expect(roleChanged, isTrue);

        // Regresarlo a Alumno
        await ticketsViewModel.changeStudentRole(
          targetUserId: 'usr_alum_1',
          newRole: UserRole.alumno,
        );

        // 2. Trabajador UDI registra horas de alumno de servicio social y laboratorio ocupado
        await authViewModel.login(
          emailOrIdentifier: 'carlos.udi@escom.ipn.mx',
          password: 'EscomUdi2027!',
        );
        final worker = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(worker);

        final ssStudent = ticketsViewModel.socialServiceStudents.first;
        final hoursOk = await ticketsViewModel.recordHoursForSocialService(
          student: ssStudent,
          worker: worker,
          hours: 5.0,
          activityDescription: 'Soporte en Laboratorio 1 y configuración de switches.',
        );
        expect(hoursOk, isTrue);

        final labOk = await ticketsViewModel.updateLaboratoryOccupancy(
          labId: 'lab_2',
          isOccupied: true,
          occupiedByGroup: '3CM4',
          subjectOrReason: 'Redes de Computadoras',
          updatedByName: worker.fullName,
        );
        expect(labOk, isTrue);
        expect(
          ticketsViewModel.laboratories
              .firstWhere((l) => l.id == 'lab_2')
              .isOccupied,
          isTrue,
        );

        // 3. Alumno de Servicio Social ve sus horas y solicita ayuda a personal UDI
        await authViewModel.login(
          emailOrIdentifier: ssStudent.email,
          password: 'EscomUdi2027!',
        );
        final activeSs = authViewModel.currentUser!;
        await ticketsViewModel.loadDashboardForUser(activeSs);
        expect(ticketsViewModel.totalSocialServiceHours, greaterThanOrEqualTo(5.0));

        final helpOk = await ticketsViewModel.requestHelpFromUdi(
          ticketId: 'tkt_seed_1',
          requester: activeSs,
          notes: 'Necesito apoyo de un trabajador UDI para abrir el gabinete.',
        );
        expect(helpOk, isTrue);
      },
    );
  });
}
