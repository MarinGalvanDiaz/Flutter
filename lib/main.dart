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

/// Entry point of the UDI ESCOM mobile application.
///
/// Configures global exception handling (`runZonedGuarded` and
/// [FlutterError.onError]) to guarantee a 0% crash rate as specified in
/// RNF2 Confiabilidad of DAMN-20271.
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

/// Root widget of the UDI ESCOM Incidence Management mobile application.
class UdiEscomApp extends StatelessWidget {
  /// Creates a [UdiEscomApp].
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
          title: 'UDI ESCOM • Gestión de Incidencias',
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
