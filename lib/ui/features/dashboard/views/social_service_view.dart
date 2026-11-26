import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// View for Social Service Students (`servicio_social`):
/// - Displays accumulated social service hours registered by UDI workers.
/// - Allows requesting help from other UDI personnel to solve a problem on a ticket.
/// - Allows closing assigned tickets by attaching a mandatory photo of the
///   finished work.
class SocialServiceView extends StatelessWidget {
  /// Creates a [SocialServiceView].
  const SocialServiceView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  Future<void> _openCloseModal(BuildContext context, TicketModel ticket) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => CloseTicketModal(
        ticket: ticket,
        closer: currentUser,
        ticketsViewModel: ticketsViewModel,
        photoService: photoService,
      ),
    );
  }

  Future<void> _showRequestHelpDialog(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final notesCtrl = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Solicitar Ayuda UDI • ${ticket.folio}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Describe qué apoyo necesitas de otro personal de la UDI para resolver este problema:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Detalle del apoyo requerido',
                  hintText:
                      'Ej. Se requiere acceso al IDF del laboratorio o pieza de reemplazo...',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () async {
                if (notesCtrl.text.trim().isEmpty) return;
                final ok = await ticketsViewModel.requestHelpFromUdi(
                  ticketId: ticket.id,
                  requester: currentUser,
                  notes: notesCtrl.text.trim(),
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop(ok);
                }
              },
              icon: const Icon(Icons.support_agent_rounded, size: 18),
              label: const Text('Enviar Solicitud a UDI'),
            ),
          ],
        );
      },
    );

    if (sent == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud de ayuda enviada al personal de la UDI.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tickets = ticketsViewModel.filteredTickets;
    final hoursList = ticketsViewModel.socialServiceHours;
    final totalHours = ticketsViewModel.totalSocialServiceHours;
    const goalHours = 480.0;
    final progress = (totalHours / goalHours).clamp(0.0, 1.0);

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          // 1. Mis Horas de Servicio Social Card
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Row(
                        children: <Widget>[
                          Icon(
                            Icons.access_time_filled_rounded,
                            color: Color(0xFF0D9488),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Mis Horas de Servicio Social',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${totalHours.toStringAsFixed(1)} / 480 hrs',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0D9488),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE2E8F0),
                      color: const Color(0xFF0D9488),
                    ),
                  ),
                  if (hoursList.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    const Text(
                      'Últimos registros validados por Trabajadores UDI:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...hoursList.take(3).map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.verified_outlined,
                              size: 15,
                              color: EscomTheme.successGreen,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '+${entry.hours.toStringAsFixed(1)} hrs • ${entry.activityDescription} (Por: ${entry.recordedByName})',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          // 2. Panel de Tickets Asignados y Solicitud de Ayuda
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Tickets Asignados • ${currentUser.fullName}',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Puedes solicitar ayuda de otro personal de la UDI si requieres apoyo técnico, o cerrar el ticket adjuntando la foto del trabajo terminado.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ),
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Buscar en mis tickets asignados...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (tickets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.task_alt_rounded,
                      size: 42,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No tienes tickets pendientes asignados a tu cuenta de Servicio Social.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            )
          else
            ...tickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TicketDetailView(
                        ticketId: ticket.id,
                        currentUser: currentUser,
                        ticketsViewModel: ticketsViewModel,
                        photoService: photoService,
                      ),
                    ),
                  );
                },
                onRequestHelp: () => _showRequestHelpDialog(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
