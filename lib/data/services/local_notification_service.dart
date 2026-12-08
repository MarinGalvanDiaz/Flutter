import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Dispatches native local notifications on the mobile device (RF3) when:
/// - A report is created or queued offline
/// - Offline reports automatically synchronize when internet returns
/// - The Jefe de la UDI activates the global internet outage alert
/// - A report is closed with finished-work photo evidence
class LocalNotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  int _notificationIdCounter = 100;

  /// Initializes Android and iOS local notification channels.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );
      await _plugin.initialize(settings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();

      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      _initialized = true;
    } on Object {
      // Gracefully ignore in headless unit test runner.
      _initialized = false;
    }
  }

  /// Triggers an immediate local notification on the user's device.
  Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    if (!_initialized) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'udi_escom_channel_v1',
        'Notificaciones UDI ESCOM',
        channelDescription:
            'Avisos de tickets, sincronización offline y alertas globales de red de la ESCOM.',
        importance: Importance.max,
        priority: Priority.high,
      );
      const iosDetails = DarwinNotificationDetails();
      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
      await _plugin.show(
        _notificationIdCounter++,
        title,
        body,
        details,
      );
    } on Object {
      // Never crash on notification permission denial (RNF2 Confiabilidad).
    }
  }
}
