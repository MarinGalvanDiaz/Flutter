import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/offline_sync_banner.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Dashboard for the Jefe de la UDI (`jefe_udi`):
/// - Global Internet Outage toggle button (broadcasts banner to all ESCOM students)
/// - "Mandar a los elementos" auto-assignment button (Least Active Workload / Round-Robin)
/// - Manual worker assignment & social service assignment
/// - Real-time search, category/status filters, and full ticket CRUD
class JefeDashboardView extends StatelessWidget {
  /// Creates a [JefeDashboardView].
  const JefeDashboardView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  Future<void> _showManualWorkerAssignSheet(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final workers = ticketsViewModel.workers;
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
                'Asignar Ticket ${ticket.folio} a Trabajador UDI',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Selecciona manualmente al elemento de la UDI o usa el botón de auto-asignación por menor carga:',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ...workers.map((worker) {
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: EscomTheme.escomBlue,
                    child: Icon(
                      Icons.engineering_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    worker.fullName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(worker.email),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: EscomTheme.escomBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${worker.activeAssignedTickets} activos',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: EscomTheme.escomBlue,
                      ),
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await ticketsViewModel.assignToWorker(
                      ticketId: ticket.id,
                      workerId: worker.id,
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
                'Asignar ${ticket.folio} a Servicio Social',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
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
                  subtitle: Text('Boleta: ${student.identifier}'),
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

  Future<void> _showRoleConversionSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: ticketsViewModel,
          builder: (context, _) {
            final users = ticketsViewModel.allStudentAndSocialServiceUsers;
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Modificar Tipo de Usuario (Alumno ↔ Servicio Social)',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Como Jefe de la UDI puedes habilitar a un Alumno de la ESCOM como Alumno de Servicio Social (o regresarlo a Alumno):',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: users.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final u = users[idx];
                        final isSocialService =
                            u.role == UserRole.servicioSocial;
                        final targetRole = isSocialService
                            ? UserRole.alumno
                            : UserRole.servicioSocial;

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: isSocialService
                                ? const Color(0xFF0D9488)
                                : EscomTheme.escomCyan,
                            child: Icon(
                              isSocialService
                                  ? Icons.school_rounded
                                  : Icons.person_outline_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            u.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            'Boleta: ${u.identifier} • Rol actual: ${u.role.displayName}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: () {
                              ticketsViewModel.changeStudentRole(
                                targetUserId: u.id,
                                newRole: targetRole,
                              );
                            },
                            child: Text(
                              isSocialService
                                  ? 'Pasar a Alumno'
                                  : 'Pasar a S. Social',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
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

  @override
  Widget build(BuildContext context) {
    final alert = ticketsViewModel.systemAlert;
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // Connectivity & Offline Queue Status
          OfflineSyncBanner(
            isOnline: ticketsViewModel.isOnline,
            pendingOfflineCount: ticketsViewModel.pendingOfflineReports.length,
            isSyncing: ticketsViewModel.isSyncingOffline,
            onSyncNow: () =>
                ticketsViewModel.syncOfflineReportsNow(currentUser),
            onToggleSimulatedOffline:
                ticketsViewModel.toggleSimulatedOfflineMode,
          ),

          // 1. Global Internet Outage Control Button for Jefe de la UDI
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: alert.internetOutageActive
                  ? const Color(0xFFFEF2F2)
                  : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: alert.internetOutageActive
                    ? EscomTheme.outageAlertRed
                    : const Color(0xFFCBD5E1),
                width: alert.internetOutageActive ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (alert.internetOutageActive
                                ? EscomTheme.outageAlertRed
                                : EscomTheme.escomBlue)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        alert.internetOutageActive
                            ? Icons.wifi_off_rounded
                            : Icons.wifi_tethering_rounded,
                        color: alert.internetOutageActive
                            ? EscomTheme.outageAlertRed
                            : EscomTheme.escomBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            alert.internetOutageActive
                                ? 'FALLA GENERAL EN INTERNET ACTIVA'
                                : 'Control de Falla General en Internet (ESCOM)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: alert.internetOutageActive
                                  ? EscomTheme.outageAlertRed
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Si lo activas, muestra a todos los alumnos un aviso global para evitar que se llene de reportes de internet.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: alert.internetOutageActive,
                      activeThumbColor: EscomTheme.outageAlertRed,
                      onChanged: (value) {
                        ticketsViewModel.toggleGlobalInternetOutage(
                          jefeUser: currentUser,
                          active: value,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: alert.internetOutageActive
                          ? EscomTheme.successGreen
                          : EscomTheme.outageAlertRed,
                    ),
                    onPressed: () {
                      ticketsViewModel.toggleGlobalInternetOutage(
                        jefeUser: currentUser,
                        active: !alert.internetOutageActive,
                      );
                    },
                    icon: Icon(
                      alert.internetOutageActive
                          ? Icons.check_circle_outline_rounded
                          : Icons.campaign_rounded,
                    ),
                    label: Text(
                      alert.internetOutageActive
                          ? 'Desactivar Aviso (Internet Restablecido)'
                          : 'Reportar Falla General en Internet a Todos los Alumnos',
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Metrics Row + Bulk Auto-Assign Button ("Mandar a los elementos")
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricCard(
                  label: 'Abiertos',
                  count: ticketsViewModel.openTicketsCount,
                  color: const Color(0xFF2563EB),
                  icon: Icons.inbox_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'Asignados',
                  count: ticketsViewModel.inProgressTicketsCount,
                  color: EscomTheme.warningAmber,
                  icon: Icons.engineering_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'Cerrados',
                  count: ticketsViewModel.closedTicketsCount,
                  color: EscomTheme.successGreen,
                  icon: Icons.verified_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Auto-assign all pending tickets button
          ElevatedButton.icon(
            onPressed: ticketsViewModel.autoAssignAllPending,
            icon: const Icon(Icons.bolt_rounded),
            label: const Text(
              'Mandar Pendientes a los Elementos (Auto-Asignar Equitativo)',
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _showRoleConversionSheet(context),
            icon: const Icon(Icons.swap_horiz_rounded),
            label: const Text(
              'Modificar Tipo de Usuario (Alumno ↔ Servicio Social)',
            ),
          ),
          const SizedBox(height: 16),

          // 3. Search and Filters Bar (RF2)
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: InputDecoration(
              hintText: 'Buscar por folio, laboratorio, equipo o boleta...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: ticketsViewModel.searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: ticketsViewModel.clearFilters,
                      icon: const Icon(Icons.clear_rounded),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                FilterChip(
                  label: const Text('Todos'),
                  selected: ticketsViewModel.selectedStatusFilter == null &&
                      ticketsViewModel.selectedTypeFilter == null,
                  onSelected: (_) => ticketsViewModel.clearFilters(),
                ),
                const SizedBox(width: 8),
                ...TicketStatus.values.map((status) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(status.label),
                      selected: ticketsViewModel.selectedStatusFilter == status,
                      onSelected: (selected) {
                        ticketsViewModel
                            .setStatusFilter(selected ? status : null);
                      },
                    ),
                  );
                }),
                ...TicketType.values.map((type) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(type.label),
                      selected: ticketsViewModel.selectedTypeFilter == type,
                      onSelected: (selected) {
                        ticketsViewModel.setTypeFilter(selected ? type : null);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Ticket List
          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (tickets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.assignment_turned_in_outlined,
                      size: 42,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No se encontraron tickets con los filtros actuales.',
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
                onAutoAssignWorker: () =>
                    ticketsViewModel.autoAssignSingleTicket(ticket.id),
                onManualAssignWorker: () =>
                    _showManualWorkerAssignSheet(context, ticket),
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  final String label;
  final int count;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}
