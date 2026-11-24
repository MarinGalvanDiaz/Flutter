import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// View for UDI Workers (`trabajador_udi`):
/// - Sees tickets assigned to them by the Jefe de la UDI.
/// - Can assign/delegate tickets to Social Service students (`servicio_social`).
/// - Can close tickets directly by attaching a photo of the finished work.
class WorkerTicketsView extends StatelessWidget {
  /// Creates a [WorkerTicketsView].
  const WorkerTicketsView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  Future<void> _showAssignSocialServiceSheet(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final students = ticketsViewModel.socialServiceStudents;
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Delegar ${ticket.folio} a Alumno de Servicio Social',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Selecciona al alumno de servicio social que atenderá la incidencia:',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ...students.map((student) {
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF0D9488),
                    child: Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    student.fullName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle:
                      Text('Boleta: ${student.identifier} • ${student.email}'),
                  trailing: Text(
                    '${student.activeAssignedTickets} activos',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await ticketsViewModel.assignToSocialService(
                      ticketId: ticket.id,
                      socialServiceUserId: student.id,
                    );
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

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

  @override
  Widget build(BuildContext context) {
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          InternetOutageBanner(alert: ticketsViewModel.systemAlert),
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Panel de Trabajador UDI • ${currentUser.fullName}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Puedes delegar tus tickets asignados a los alumnos de Servicio Social o cerrarlos directamente añadiendo la foto del trabajo terminado.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ),
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Filtrar mis tickets asignados...',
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
                      Icons.inbox_outlined,
                      size: 42,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No tienes tickets asignados en este momento.',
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
                onAssignSocialService: () =>
                    _showAssignSocialServiceSheet(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
