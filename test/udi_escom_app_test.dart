import 'package:flutter_test/flutter_test.dart';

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
    apiClient = ApiClientService(secureStorage: secureStorage);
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
  });
}
