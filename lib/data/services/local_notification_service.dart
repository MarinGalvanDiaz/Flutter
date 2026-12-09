import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Emite notificaciones locales nativas en el dispositivo móvil (RF3) cuando:
/// - Se crea o encola un reporte en modo sin conexión
/// - Los reportes offline se sincronizan automáticamente al volver el internet
/// - El Jefe de la UDI activa la alerta global de falla en el servicio de internet
/// - Se cierra un reporte con evidencia fotográfica del trabajo terminado
class LocalNotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  int _notificationIdCounter = 100;

  /// Inicializa los canales de notificación local para Android e iOS y solicita permisos.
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
      // Ignorar de forma segura en ejecutores de pruebas unitarias sin interfaz (headless).
      _initialized = false;
    }
  }

  /// Muestra de inmediato una notificación local en el dispositivo con [title] y [body].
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
      // Nunca provocar un cierre inesperado si el usuario deniega permisos de notificación (RNF2 Confiabilidad).
    }
  }
}
