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

/// Dedicated Tickets menu for UDI Workers (`trabajador_udi`):
/// - Displays tickets assigned to the worker.
/// - Allows delegating tickets to Social Service students (with name search).
/// - Allows closing tickets with mandatory finished-work photo evidence.
///
/// Other utilities (`Levantar Ticket`, `Ocupación de Laboratorios`,
/// `Horas de Servicio Social` when designated, and `Speedtest ESCOM`) live in
/// their own dedicated modular menus.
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
    String localQuery = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = localQuery.trim().toLowerCase();
            final students = ticketsViewModel.socialServiceStudents.where((s) {
              if (q.isEmpty) return true;
              return s.fullName.toLowerCase().contains(q) ||
                  s.identifier.toLowerCase().contains(q) ||
                  s.email.toLowerCase().contains(q);
            }).toList();

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Delegar ${ticket.folio} a Servicio Social',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Selecciona o busca por nombre al alumno de servicio social que atenderá la incidencia:',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (val) => setSheetState(() => localQuery = val),
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre o boleta...',
                      prefixIcon: Icon(Icons.person_search_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (students.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'No se encontraron alumnos de servicio social.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final student = students[idx];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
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
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'Boleta: ${student.identifier} • ${student.email}',
                            ),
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
                        },
                      ),
                    ),
                ],
              ),
            );
          },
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
    final isHoursRegistrar =
        ticketsViewModel.canUserManageSocialServiceHours(currentUser);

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
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: EscomTheme.escomBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.engineering_rounded,
                      color: EscomTheme.escomBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Mis Tickets Asignados • ${currentUser.fullName}',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isHoursRegistrar
                              ? 'Delega tickets a Servicio Social o ciérralos con foto. Eres el encargado designado para el menú Horas S.S.'
                              : 'Delega tickets a Servicio Social o ciérralos con evidencia fotográfica obligatoria.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Filtrar mis tickets por folio, laboratorio o equipo...',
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
