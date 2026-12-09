import 'package:material_ui/material_ui.dart';

import '../theme/escom_theme.dart';

/// Franja compacta de estado de conectividad y sincronización sin conexión en Pocket UDI.
///
/// Se muestra de forma destacada cuando no hay red o existen reportes pendientes
/// en SQLite, y permanece discreta cuando hay conexión activa.
class OfflineSyncBanner extends StatelessWidget {
  /// Crea un [OfflineSyncBanner] con los controles de sincronización y modo offline simulado.
  const OfflineSyncBanner({
    super.key,
    required this.isOnline,
    required this.pendingOfflineCount,
    required this.isSyncing,
    required this.onSyncNow,
    required this.onToggleSimulatedOffline,
  });

  final bool isOnline;
  final int pendingOfflineCount;
  final bool isSyncing;
  final VoidCallback onSyncNow;
  final ValueChanged<bool> onToggleSimulatedOffline;

  @override
  Widget build(BuildContext context) {
    // Resalta el banner en ámbar cuando falta red o hay cola pendiente por subir.
    final isAttention = !isOnline || pendingOfflineCount > 0;
    final bgColor = isAttention ? EscomTheme.warningBg : Colors.white;
    final accentColor =
        isAttention ? EscomTheme.warningAmber : EscomTheme.escomBlue;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_rounded,
            color: accentColor,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isOnline
                    ? (pendingOfflineCount > 0
                        ? '$pendingOfflineCount ticket(s) en SQLite listos para sincronizar'
                        : 'Sincronización activa con el servidor UDI')
                  : 'Sin red · Guardando reportes en SQLite ($pendingOfflineCount en cola)',
              style: TextStyle(
                color: accentColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (pendingOfflineCount > 0 && isOnline)
            TextButton(
              onPressed: isSyncing ? null : onSyncNow,
              child: Text(isSyncing ? 'Subiendo…' : 'Subir'),
            ),
          SizedBox(
            height: 28,
            child: Switch(
              value: !isOnline,
              activeThumbColor: EscomTheme.warningAmber,
              onChanged: onToggleSimulatedOffline,
            ),
          ),
        ],
      ),
    );
  }
}
