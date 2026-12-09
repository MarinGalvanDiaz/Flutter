import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Monitorea la conectividad de red en tiempo real y dispara automáticamente la carga
/// de los reportes offline almacenados en SQLite en cuanto regresa el acceso a internet.
class ConnectivitySyncService extends ChangeNotifier {
  /// Crea una instancia de [ConnectivitySyncService], permitiendo inyectar un
  /// objeto [Connectivity] personalizado para pruebas unitarias.
  ConnectivitySyncService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<ConnectivityResult>? _subscription;

  bool _hasNetworkConnection = true;
  bool _simulateOfflineMode = false;

  /// Callback invocado automáticamente cada vez que el dispositivo pasa de estado sin conexión a en línea.
  Future<void> Function()? onInternetRestored;

  /// Indica si la aplicación cuenta actualmente con conectividad efectiva a internet.
  bool get isOnline => _hasNetworkConnection && !_simulateOfflineMode;

  /// Indica si el modo de simulación sin conexión está activo para pruebas en vivo.
  bool get isSimulatedOffline => _simulateOfflineMode;

  /// Inicia la escucha de cambios de conectividad del sistema operativo.
  Future<void> initialize() async {
    try {
      final initial = await _connectivity.checkConnectivity();
      _hasNetworkConnection = initial != ConnectivityResult.none;
      _subscription = _connectivity.onConnectivityChanged.listen((result) {
        final wasOnline = isOnline;
        _hasNetworkConnection = result != ConnectivityResult.none;
        notifyListeners();
        if (!wasOnline && isOnline && onInternetRestored != null) {
          unawaited(onInternetRestored!());
        }
      });
    } on Object {
      _hasNetworkConnection = true;
    }
  }

  /// Alterna el modo simulado sin conexión ([offline]) para que los evaluadores
  /// puedan probar la persistencia local de reportes y su resincronización automática
  /// sin desconectar el Wi-Fi del dispositivo.
  Future<void> setSimulatedOfflineMode(bool offline) async {
    final wasOnline = isOnline;
    _simulateOfflineMode = offline;
    notifyListeners();
    if (!wasOnline && isOnline && onInternetRestored != null) {
      await onInternetRestored!();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
