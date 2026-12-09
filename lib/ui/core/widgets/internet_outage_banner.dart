import 'package:material_ui/material_ui.dart';

import '../../../domain/models/system_alert_model.dart';
import '../theme/escom_theme.dart';
import 'pocket_udi_widgets.dart';

/// Banner global de alerta por incidencia mostrado en las vistas de inicio cuando
/// lo activa el Jefe de la UDI; sigue el estilo de tarjetas redondeadas e insignias
/// rosa/azul marino de Pocket UDI.
class InternetOutageBanner extends StatelessWidget {
  /// Crea un [InternetOutageBanner] a partir del estado de [alert].
  const InternetOutageBanner({
    super.key,
    required this.alert,
  });

  /// Modelo con el estado actual de la alerta global del sistema.
  final SystemAlertModel alert;

  @override
  Widget build(BuildContext context) {
    // Oculta por completo el banner cuando no hay una falla global activa.
    if (!alert.internetOutageActive) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EscomTheme.highPriorityBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: EscomTheme.ipnGuinda.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.wifi_off_rounded,
                color: EscomTheme.ipnGuinda,
                size: 20,
              ),
              SizedBox(width: 8),
              PocketPillBadge(
                label: 'Incidencia global activa',
                backgroundColor: Colors.white,
                textColor: EscomTheme.ipnGuinda,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            alert.outageMessage,
            style: const TextStyle(
              color: EscomTheme.textPrimary,
              fontSize: 14.5,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
