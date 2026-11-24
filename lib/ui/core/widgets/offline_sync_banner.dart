import 'package:material_ui/material_ui.dart';

import '../theme/escom_theme.dart';

/// Displays the live connectivity state and the SQLite offline report queue.
///
/// Allows testing offline report creation and automatic upload when internet
/// connectivity returns.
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
    final bgColor = isOnline
        ? (pendingOfflineCount > 0
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFECFDF5))
        : const Color(0xFFFFF7ED);

    final borderColor = isOnline
        ? (pendingOfflineCount > 0
            ? EscomTheme.warningAmber
            : EscomTheme.successGreen)
        : EscomTheme.warningAmber;

    final textColor = isOnline
        ? (pendingOfflineCount > 0
            ? const Color(0xFF92400E)
            : const Color(0xFF065F46))
        : const Color(0xFF9A3412);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                isOnline ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                color: textColor,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isOnline
                      ? (pendingOfflineCount > 0
                          ? 'Conectado • $pendingOfflineCount reporte(s) en cola SQLite listos para subir'
                          : 'Conectado a UDI ESCOM (PostgreSQL & Mailtrap activos)')
                      : 'Modo Sin Internet • Los reportes se guardarán en SQLite local y se subirán al reconectar',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
              if (pendingOfflineCount > 0 && isOnline)
                TextButton.icon(
                  onPressed: isSyncing ? null : onSyncNow,
                  icon: isSyncing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Subir ahora'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Cola local SQLite: $pendingOfflineCount pendiente(s)',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.85),
                  fontSize: 11.5,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Simular Sin Internet:',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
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
            ],
          ),
        ],
      ),
    );
  }
}
