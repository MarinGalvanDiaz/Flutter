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

/// View for Social Service Students (`servicio_social`):
/// - Displays tickets assigned to them by UDI workers.
/// - Allows closing assigned tickets by attaching a mandatory photo of the
///   finished work, sending Mailtrap emails to the closer, Jefe UDI, and
///   reporting student.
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
                    'Servicio Social UDI • ${currentUser.fullName}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Aquí aparecen los reportes que te fueron asignados. Para cerrarlos es obligatorio añadir una fotografía del trabajo terminado.',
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
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
