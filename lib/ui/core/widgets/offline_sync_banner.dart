import 'package:material_ui/material_ui.dart';

import '../theme/escom_theme.dart';

/// Aviso automático de conectividad sin conexión y cola de sincronización en SQLite.
///
/// Se muestra únicamente cuando el dispositivo pierde conexión a internet o
/// existen reportes pendientes por subir; no incluye controles manuales para
/// forzar el modo sin conexión.
class OfflineSyncBanner extends StatelessWidget {
  /// Crea un [OfflineSyncBanner] informativo de solo lectura respecto al estado de red.
  const OfflineSyncBanner({
    super.key,
    required this.isOnline,
    required this.pendingOfflineCount,
    required this.isSyncing,
    required this.onSyncNow,
  });

  final bool isOnline;
  final int pendingOfflineCount;
  final bool isSyncing;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    // Si hay conexión y no quedan reportes pendientes, no es necesario mostrar aviso.
    if (isOnline && pendingOfflineCount == 0) {
      return const SizedBox.shrink();
    }

    final title = !isOnline
        ? 'Sin conexión a internet'
        : 'Reportes pendientes por sincronizar';
    final subtitle = !isOnline
        ? (pendingOfflineCount > 0
            ? 'Tienes $pendingOfflineCount reporte(s) en espera. Se enviarán automáticamente al recuperar la red.'
            : 'Los reportes que levantes se guardarán en el dispositivo y se enviarán al volver la red.')
        : 'Tienes $pendingOfflineCount reporte(s) guardado(s) sin conexión listo(s) para subir.';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: EscomTheme.warningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: EscomTheme.warningAmber.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              isOnline ? Icons.cloud_upload_outlined : Icons.wifi_off_rounded,
              color: EscomTheme.warningAmber,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: EscomTheme.warningAmber,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: EscomTheme.textPrimary,
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (pendingOfflineCount > 0 && isOnline)
            TextButton(
              onPressed: isSyncing ? null : onSyncNow,
              child: Text(isSyncing ? 'Subiendo…' : 'Subir'),
            ),
        ],
      ),
    );
  }
}
