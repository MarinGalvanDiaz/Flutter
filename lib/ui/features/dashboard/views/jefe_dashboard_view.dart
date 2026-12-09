import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/offline_sync_banner.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Vistas de Pocket UDI para el Jefe de la UDI alineadas con Figma:
/// - Marco `07 · Inicio · Jefe de la UDI` cuando [isHomeOverview] es `true`
/// - Marco `08 · Todos los tickets` cuando [isHomeOverview] es `false`
/// - Marco `09 · Asignar ticket` en la hoja modal interactiva de asignación.
class JefeDashboardView extends StatelessWidget {
  /// Crea una vista [JefeDashboardView].
  const JefeDashboardView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.isHomeOverview = true,
    this.headerTrailing,
    this.onBackToHome,
    this.onOpenModule,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final bool isHomeOverview;
  final Widget? headerTrailing;
  final VoidCallback? onBackToHome;
  final ValueChanged<String>? onOpenModule;

  /// Extrae el nombre corto para el saludo inicial conservando títulos abreviados (ej. `"Ing. Laura"`).
  String _shortGreetingName() {
    final trimmed = currentUser.fullName.trim();
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts.first.endsWith('.')) {
      return '${parts[0]} ${parts[1]}';
    }
    return parts.isNotEmpty ? parts.first : trimmed;
  }

  /// Hoja modal inferior del marco `09 · Asignar ticket` en Figma con soporte
  /// tanto para `Trabajadores` como para `Servicio social`.
  Future<void> _showPocketAssignSheet(
    BuildContext context,
    TicketModel ticket, {
    bool startOnSocialService = false,
  }) async {
    bool assignToSocial = startOnSocialService;
    String? chosenUserId;
    String searchQuery = '';
    final noteCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchQuery.trim().toLowerCase();
            final candidates = assignToSocial
                ? ticketsViewModel.socialServiceStudents.where((s) {
                    if (q.isEmpty) return true;
                    return s.fullName.toLowerCase().contains(q) ||
                        s.identifier.toLowerCase().contains(q);
                  }).toList()
                : ticketsViewModel.workers.where((w) {
                    if (q.isEmpty) return true;
                    return w.fullName.toLowerCase().contains(q) ||
                        w.email.toLowerCase().contains(q);
                  }).toList();

            if (chosenUserId == null && candidates.isNotEmpty) {
              chosenUserId = candidates.first.id;
            }

            final folio = ticket.folio.startsWith('#')
                ? ticket.folio
                : '#${ticket.folio}';

            return Container(
              decoration: const BoxDecoration(
                color: EscomTheme.canvasGray,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    PocketScreenHeader(
                      title: 'Asignar ticket',
                      subtitle:
                          '$folio · ${ticket.laboratory ?? ticket.type.label}',
                      onBack: () => Navigator.of(ctx).pop(),
                    ),

                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  ticket.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: EscomTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Prioridad alta · ${ticket.equipmentCode ?? ticket.createdByName}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: EscomTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const PocketMascotImage(width: 68, height: 86),
                      ],
                    ),
                    const SizedBox(height: 18),

                    const Text(
                      'Selecciona un responsable',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: EscomTheme.escomBlue,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: <Widget>[
                        PocketFilterPill(
                          label: 'Trabajadores',
                          selected: !assignToSocial,
                          unselectedSoftBlue: true,
                          onTap: () {
                            setSheetState(() {
                              assignToSocial = false;
                              chosenUserId = ticketsViewModel.workers.isNotEmpty
                                  ? ticketsViewModel.workers.first.id
                                  : null;
                            });
                          },
                        ),
                        const SizedBox(width: 10),
                        PocketFilterPill(
                          label: 'Servicio social',
                          selected: assignToSocial,
                          unselectedSoftBlue: true,
                          onTap: () {
                            setSheetState(() {
                              assignToSocial = true;
                              chosenUserId = ticketsViewModel
                                      .socialServiceStudents.isNotEmpty
                                  ? ticketsViewModel
                                      .socialServiceStudents.first.id
                                  : null;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (assignToSocial) ...<Widget>[
                      TextField(
                        onChanged: (val) =>
                            setSheetState(() => searchQuery = val),
                        decoration: const InputDecoration(
                          hintText: 'Buscar alumno por nombre o boleta…',
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: candidates.length,
                        itemBuilder: (_, idx) {
                          final person = candidates[idx];
                          final selected = person.id == chosenUserId;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(15),
                                onTap: () => setSheetState(
                                  () => chosenUserId = person.id,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(15),
                                    border: selected
                                        ? Border.all(
                                            color: EscomTheme.escomCyan,
                                            width: 2,
                                          )
                                        : null,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      const PocketPngIcon(
                                        assetPath: 'assets/icons/user_navy.png',
                                        fallbackIcon:
                                            Icons.person_outline_rounded,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              person.fullName,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w700,
                                                color: EscomTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${assignToSocial ? "Servicio social" : "Trabajador UDI"} · ${person.activeAssignedTickets} tickets activos',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                color: EscomTheme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (selected)
                                        const PocketPillBadge(
                                          label: 'Elegido',
                                          backgroundColor: EscomTheme.softBlue,
                                          textColor: EscomTheme.escomCyan,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 8),
                    const Text(
                      'Nota para el responsable (opcional)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: EscomTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Revisar conexión eléctrica del equipo.',
                      ),
                    ),
                    const SizedBox(height: 18),

                    ElevatedButton(
                      onPressed: chosenUserId == null
                          ? null
                          : () async {
                              final targetId = chosenUserId!;
                              Navigator.of(ctx).pop();
                              if (assignToSocial) {
                                await ticketsViewModel.assignToSocialService(
                                  ticketId: ticket.id,
                                  socialServiceUserId: targetId,
                                );
                              } else {
                                await ticketsViewModel.assignToWorker(
                                  ticketId: ticket.id,
                                  workerId: targetId,
                                );
                              }
                            },
                      child: const Text('Confirmar asignación'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Abre la hoja modal para cerrar el [ticket] adjuntando evidencia fotográfica obligatoria.
  Future<void> _openCloseModal(BuildContext context, TicketModel ticket) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CloseTicketModal(
        ticket: ticket,
        closer: currentUser,
        ticketsViewModel: ticketsViewModel,
        photoService: photoService,
      ),
    );
  }

  /// Navega a la pantalla de detalle del [ticket] seleccionado.
  void _openTicketDetail(BuildContext context, TicketModel ticket) {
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
  }

  @override
  Widget build(BuildContext context) {
    if (!isHomeOverview) {
      return _buildAllTicketsTab(context);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pendingTickets = ticketsViewModel.allTickets
        .where((t) => !t.status.isClosed)
        .take(4)
        .toList();

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Hola, ${_shortGreetingName()}',
            subtitle: 'Jefe de la UDI',
            trailing: headerTrailing,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          if (ticketsViewModel.pendingWorkerApprovals.isNotEmpty) ...<Widget>[
            Material(
              color: EscomTheme.warningBg,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onOpenModule?.call('jefe_students'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.verified_user_outlined,
                        color: EscomTheme.warningAmber,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Solicitudes de trabajadores UDI (${ticketsViewModel.pendingWorkerApprovals.length})',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: EscomTheme.escomBlue,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Hay trabajadores con correo verificado esperando tu aprobación.',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: EscomTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: EscomTheme.escomBlue,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Tarjeta principal destacada acorde al marco 07 · Inicio · Jefe de la UDI en Figma.
          const PocketHeroBannerCard(
            headline: 'Un campus\nconectado.',
            subtitle: 'Gestiona al equipo\ny sus solicitudes.',
          ),
          const SizedBox(height: 24),

          Text(
            'Tu jornada en resumen',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: <Widget>[
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(
                    ticketsViewModel.openTicketsCount,
                  ),
                  label: 'Abiertos',
                  onTap: () => onOpenModule?.call('jefe_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(
                    ticketsViewModel.inProgressTicketsCount,
                  ),
                  label: 'Asignados',
                  onTap: () => onOpenModule?.call('jefe_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(
                    ticketsViewModel.closedTicketsCount,
                  ),
                  label: 'Cerrados',
                  onTap: () => onOpenModule?.call('jefe_tickets'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          Text(
            'Accesos rápidos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 12),

          // Cuadrícula 2x2 de accesos rápidos acorde al marco 07 · Inicio · Jefe de la UDI en Figma.
          Row(
            children: <Widget>[
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Asignar tickets',
                  iconAsset: 'assets/icons/ticket_navy.png',
                  fallbackIcon: Icons.confirmation_number_outlined,
                  highlighted: true,
                  onTap: () {
                    if (pendingTickets.isNotEmpty) {
                      _showPocketAssignSheet(context, pendingTickets.first);
                    } else {
                      onOpenModule?.call('jefe_tickets');
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Incidencia global',
                  iconAsset: 'assets/icons/bell.png',
                  fallbackIcon: Icons.notifications_none_rounded,
                  onTap: () => onOpenModule?.call('jefe_outage'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Usuarios y roles',
                  iconAsset: 'assets/icons/users_navy.png',
                  fallbackIcon: Icons.people_outline_rounded,
                  onTap: () => onOpenModule?.call('jefe_students'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Todos los tickets',
                  iconAsset: 'assets/icons/file.png',
                  fallbackIcon: Icons.description_outlined,
                  onTap: () => onOpenModule?.call('jefe_tickets'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Fila secundaria para mantener Laboratorios y Horas de Servicio a un toque de distancia.
          Row(
            children: <Widget>[
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Laboratorios',
                  iconAsset: 'assets/icons/lab_navy.png',
                  fallbackIcon: Icons.desktop_windows_outlined,
                  onTap: () => onOpenModule?.call('lab_occupancy'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Horas servicio',
                  iconAsset: 'assets/icons/clock_navy.png',
                  fallbackIcon: Icons.access_time_rounded,
                  onTap: () => onOpenModule?.call('social_hours'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PocketSoftBlueButton(
            label: 'Auto-asignar pendientes a elementos',
            icon: Icons.bolt_rounded,
            onPressed: ticketsViewModel.autoAssignAllPending,
          ),
          const SizedBox(height: 24),

          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Tickets por atender',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : EscomTheme.escomBlue,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => onOpenModule?.call('jefe_tickets'),
                child: const Text('Ver todos'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (pendingTickets.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'No hay tickets pendientes por atender.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else
            ...pendingTickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () => _openTicketDetail(context, ticket),
                onAutoAssignWorker: () =>
                    ticketsViewModel.autoAssignSingleTicket(ticket.id),
                onManualAssignWorker: () =>
                    _showPocketAssignSheet(context, ticket),
                onAssignSocialService: () => _showPocketAssignSheet(
                  context,
                  ticket,
                  startOnSocialService: true,
                ),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }

  /// Construye la pestaña completa de supervisión y filtros (`08 · Todos los tickets` en Figma).
  Widget _buildAllTicketsTab(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Todos los tickets',
            subtitle: 'Supervisa, filtra y asigna las solicitudes del campus.',
            onBack: onBackToHome,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),
          if (!ticketsViewModel.isOnline ||
              ticketsViewModel.pendingOfflineReports.isNotEmpty)
            OfflineSyncBanner(
              isOnline: ticketsViewModel.isOnline,
              pendingOfflineCount:
                  ticketsViewModel.pendingOfflineReports.length,
              isSyncing: ticketsViewModel.isSyncingOffline,
              onSyncNow: () =>
                  ticketsViewModel.syncOfflineReportsNow(currentUser),
              onToggleSimulatedOffline:
                  ticketsViewModel.toggleSimulatedOfflineMode,
            ),

          PocketSoftBlueButton(
            label: 'Auto-asignar pendientes equitativamente',
            icon: Icons.bolt_rounded,
            onPressed: ticketsViewModel.autoAssignAllPending,
          ),
          const SizedBox(height: 14),

          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C44) : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              onChanged: ticketsViewModel.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Buscar por folio, laboratorio, equipo o boleta',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(14),
                  child: PocketPngIcon(
                    assetPath: 'assets/icons/search.png',
                    fallbackIcon: Icons.search_rounded,
                    size: 22,
                  ),
                ),
                suffixIcon: ticketsViewModel.searchQuery.isNotEmpty
                    ? IconButton(
                        onPressed: ticketsViewModel.clearFilters,
                        icon: const Icon(Icons.clear_rounded),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                PocketFilterPill(
                  label: 'Todos',
                  selected: ticketsViewModel.selectedStatusFilter == null &&
                      ticketsViewModel.selectedTypeFilter == null,
                  onTap: ticketsViewModel.clearFilters,
                ),
                const SizedBox(width: 8),
                ...TicketStatus.values.map((status) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PocketFilterPill(
                      label: status.label,
                      selected: ticketsViewModel.selectedStatusFilter == status,
                      onTap: () {
                        ticketsViewModel.setStatusFilter(
                          ticketsViewModel.selectedStatusFilter == status
                              ? null
                              : status,
                        );
                      },
                    ),
                  );
                }),
                ...TicketType.values.map((type) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PocketFilterPill(
                      label: type.label,
                      selected: ticketsViewModel.selectedTypeFilter == type,
                      onTap: () {
                        ticketsViewModel.setTypeFilter(
                          ticketsViewModel.selectedTypeFilter == type
                              ? null
                              : type,
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (tickets.isEmpty)
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'No se encontraron tickets con los filtros actuales.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else
            ...tickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () => _openTicketDetail(context, ticket),
                onAutoAssignWorker: () =>
                    ticketsViewModel.autoAssignSingleTicket(ticket.id),
                onManualAssignWorker: () =>
                    _showPocketAssignSheet(context, ticket),
                onAssignSocialService: () => _showPocketAssignSheet(
                  context,
                  ticket,
                  startOnSocialService: true,
                ),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
