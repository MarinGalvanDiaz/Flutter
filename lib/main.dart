import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'data/repositories/auth_repository.dart';
import 'data/repositories/ticket_repository.dart';
import 'data/services/api_client_service.dart';
import 'data/services/connectivity_sync_service.dart';
import 'data/services/hardware_photo_service.dart';
import 'data/services/local_database_service.dart';
import 'data/services/local_notification_service.dart';
import 'data/services/secure_storage_service.dart';
import 'ui/core/theme/escom_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/login_view.dart';
import 'ui/features/dashboard/view_models/tickets_view_model.dart';
import 'ui/features/dashboard/views/main_shell_view.dart';

/// Punto de entrada principal de la aplicación móvil UDI ESCOM (PocketUDI).
///
/// Configura el manejo global de excepciones mediante `runZonedGuarded`,
/// [FlutterError.onError] y [PlatformDispatcher.instance.onError] para evitar
/// cierres inesperados (tasa de fallos del 0 %, según RNF2 Confiabilidad de DAMN-20271).
/// Además, inicializa los servicios de almacenamiento seguro, base de datos SQLite,
/// conectividad, notificaciones locales, cámara, cliente API y los ViewModels raíz.
void main() {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        debugPrint('[UDI-ESCOM Global Error Handler]: ${details.exception}');
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        debugPrint('[UDI-ESCOM Platform Error Handler]: $error');
        return true;
      };

      final secureStorage = SecureStorageService();
      final localDatabase = LocalDatabaseService();
      await localDatabase.initialize();

      final connectivityService = ConnectivitySyncService();
      await connectivityService.initialize();

      final notificationService = LocalNotificationService();
      await notificationService.initialize();

      final photoService = HardwarePhotoService();
      final apiClient = ApiClientService(secureStorage: secureStorage);

      final authRepository = AuthRepository(
        apiClient: apiClient,
        secureStorage: secureStorage,
      );

      final ticketRepository = TicketRepository(
        apiClient: apiClient,
        localDatabase: localDatabase,
        connectivityService: connectivityService,
        notificationService: notificationService,
      );

      final authViewModel = AuthViewModel(authRepository: authRepository);
      await authViewModel.initializeSession();

      final ticketsViewModel = TicketsViewModel(
        ticketRepository: ticketRepository,
        connectivityService: connectivityService,
      );

      runApp(
        UdiEscomApp(
          authViewModel: authViewModel,
          ticketsViewModel: ticketsViewModel,
          photoService: photoService,
        ),
      );
    },
    (Object error, StackTrace stackTrace) {
      debugPrint('[UDI-ESCOM Uncaught Zone Error]: $error');
    },
  );
}

/// Widget raíz de la aplicación móvil de gestión de incidencias UDI ESCOM.
///
/// Escucha los cambios de [authViewModel] para alternar dinámicamente entre
/// [LoginView] y [MainShellView], así como el tema claro/oscuro configurado.
class UdiEscomApp extends StatelessWidget {
  /// Crea una instancia de [UdiEscomApp] con sus dependencias principales:
  /// [authViewModel] para el estado de sesión y tema, [ticketsViewModel] para
  /// la gestión de reportes y [photoService] para la captura de evidencia.
  const UdiEscomApp({
    super.key,
    required this.authViewModel,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final AuthViewModel authViewModel;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authViewModel,
      builder: (context, _) {
        return MaterialApp(
          title: 'PocketUDI',
          debugShowCheckedModeBanner: false,
          theme: EscomTheme.lightTheme,
          darkTheme: EscomTheme.darkTheme,
          themeMode: authViewModel.themeMode,
          home: authViewModel.isAuthenticated
              ? MainShellView(
                  authViewModel: authViewModel,
                  ticketsViewModel: ticketsViewModel,
                  photoService: photoService,
                )
              : LoginView(authViewModel: authViewModel),
        );
      },
    );
  }
}
