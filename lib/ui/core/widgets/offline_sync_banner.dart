import 'package:material_ui/material_ui.dart';

import '../theme/escom_theme.dart';

/// Compact Pocket UDI offline sync & connectivity status strip.
///
/// Always displays prominently when offline or when there are pending SQLite
/// reports, and stays sleek and unobtrusive when online.
class OfflineSyncBanner extends StatelessWidget {
  /// Creates an [OfflineSyncBanner].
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
