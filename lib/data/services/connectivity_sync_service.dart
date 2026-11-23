import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Monitors network connectivity in real time and triggers automatic upload
/// of offline reports stored in SQLite as soon as internet access returns.
class ConnectivitySyncService extends ChangeNotifier {
  /// Creates a [ConnectivitySyncService].
  ConnectivitySyncService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<ConnectivityResult>? _subscription;

  bool _hasNetworkConnection = true;
  bool _simulateOfflineMode = false;

  /// Callback invoked automatically whenever the device transitions from
  /// offline to online.
  Future<void> Function()? onInternetRestored;

  /// Whether the app currently has effective internet connectivity.
  bool get isOnline => _hasNetworkConnection && !_simulateOfflineMode;

  /// Whether offline simulation mode is currently enabled for live testing.
  bool get isSimulatedOffline => _simulateOfflineMode;

  /// Starts listening to OS connectivity changes.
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

  /// Toggles simulated offline mode so evaluators can test offline report
  /// persistence and automatic re-upload without disconnecting Wi-Fi.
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
