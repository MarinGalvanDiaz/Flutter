import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Dedicated menu for the Jefe de la UDI to activate/deactivate the Global
/// Internet Outage Alert displayed to all ESCOM students.
class GlobalOutageMenuView extends StatefulWidget {
  /// Creates a [GlobalOutageMenuView].
  const GlobalOutageMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;

  @override
  State<GlobalOutageMenuView> createState() => _GlobalOutageMenuViewState();
}

class _GlobalOutageMenuViewState extends State<GlobalOutageMenuView> {
  late TextEditingController _messageController;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(
      text: widget.ticketsViewModel.systemAlert.outageMessage,
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final alert = widget.ticketsViewModel.systemAlert;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: alert.internetOutageActive
                    ? const Color(0xFFFEF2F2)
                    : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: alert.internetOutageActive
                      ? EscomTheme.outageAlertRed
                      : const Color(0xFFCBD5E1),
                  width: alert.internetOutageActive ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (alert.internetOutageActive
                                  ? EscomTheme.outageAlertRed
                                  : EscomTheme.escomBlue)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          alert.internetOutageActive
                              ? Icons.wifi_off_rounded
                              : Icons.wifi_tethering_rounded,
                          color: alert.internetOutageActive
                              ? EscomTheme.outageAlertRed
                              : EscomTheme.escomBlue,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              alert.internetOutageActive
                                  ? 'INCIDENCIA GLOBAL ACTIVA'
                                  : 'Incidencia Global Desactivada',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: alert.internetOutageActive
                                    ? EscomTheme.outageAlertRed
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Muestra a todos los alumnos un mensaje de falla general para evitar tickets masivos de red.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: alert.internetOutageActive,
                        activeThumbColor: EscomTheme.outageAlertRed,
                        onChanged: (val) {
                          widget.ticketsViewModel.toggleGlobalInternetOutage(
                            jefeUser: widget.currentUser,
                            active: val,
                            customMessage: _messageController.text.trim(),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _messageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Mensaje Visible para Todos los Alumnos ESCOM',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: alert.internetOutageActive
                          ? EscomTheme.successGreen
                          : EscomTheme.outageAlertRed,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: () {
                      widget.ticketsViewModel.toggleGlobalInternetOutage(
                        jefeUser: widget.currentUser,
                        active: !alert.internetOutageActive,
                        customMessage: _messageController.text.trim(),
                      );
                    },
                    icon: Icon(
                      alert.internetOutageActive
                          ? Icons.check_circle_outline_rounded
                          : Icons.campaign_rounded,
                    ),
                    label: Text(
                      alert.internetOutageActive
                          ? 'Desactivar Aviso Global (Servicio Restablecido)'
                          : 'Activar Aviso de Falla General en Internet',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
