import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Vistas operativas para el trabajador de la UDI (`trabajador_udi`) en Pocket UDI:
/// - Tablero de inicio con métricas, accesos rápidos y pendientes cuando [isHomeOverview] es `true` (Frame `12 · Inicio · Trabajador UDI`)
/// - Lista completa de tickets asignados cuando [isHomeOverview] es `false`
/// - Hoja modal para delegar tickets a servicio social (Frame `19 · Asignar · Trabajador`)
class WorkerTicketsView extends StatelessWidget {
  /// Crea una instancia de [WorkerTicketsView].
  const WorkerTicketsView({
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

  // Elimina prefijos de grado académico comunes para mostrar solo el primer nombre en el saludo.
  String _shortGreetingName() {
    final cleaned = currentUser.fullName
        .replaceAll(RegExp(r'^(Ing\.|Lic\.|M\. en C\.|Dr\.|Dra\.)\s*'), '')
        .trim();
    final parts = cleaned.split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : currentUser.fullName;
  }

  // Cuenta cuántos laboratorios del catálogo se encuentran libres en el primer bloque horario del día.
  int _countFreeLabsCurrentSlot() {
    final firstSlot = EscomCatalog.escomHourSlots.first;
    int free = 0;
    for (final code in EscomCatalog.laboratoryCodes) {
      if (!ticketsViewModel.isLabSlotOccupied(code, firstSlot)) {
        free++;
      }
    }
    return free;
  }

  /// Muestra la hoja inferior `19 · Asignar · Trabajador` para delegar un ticket a un alumno de servicio social con búsqueda local.
  Future<void> _showAssignSocialServiceSheet(
    BuildContext context,
    TicketModel ticket,
  ) async {
    String localQuery = '';
    String? chosenStudentId = ticketsViewModel.socialServiceStudents.isNotEmpty
        ? ticketsViewModel.socialServiceStudents.first.id
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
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
                      subtitle: '$folio · Delegar a servicio social',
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
                                  ticket.laboratory ?? ticket.type.label,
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
                        const PocketMascotImage(width: 68, height: 84),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (val) => setSheetState(() => localQuery = val),
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nombre o boleta…',
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (students.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'No se encontraron alumnos de servicio social.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: EscomTheme.textSecondary),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: students.length,
                          itemBuilder: (_, idx) {
                            final student = students[idx];
                            final selected = student.id == chosenStudentId;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(15),
                                  onTap: () => setSheetState(
                                    () => chosenStudentId = student.id,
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
                                          assetPath:
                                              'assets/icons/user_navy.png',
                                          fallbackIcon:
                                              Icons.person_outline_rounded,
                                          size: 24,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                student.fullName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 16.5,
                                                  color: EscomTheme.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                '${student.identifier} · ${student.activeAssignedTickets} activos',
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  color:
                                                      EscomTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (selected)
                                          const PocketPillBadge(
                                            label: 'Elegido',
                                            backgroundColor:
                                                EscomTheme.softBlue,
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
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: chosenStudentId == null
                          ? null
                          : () async {
                              final targetId = chosenStudentId!;
                              Navigator.of(ctx).pop();
                              await ticketsViewModel.assignToSocialService(
                                ticketId: ticket.id,
                                socialServiceUserId: targetId,
                              );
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

  // Abre el modal para cerrar el ticket adjuntando fotografía obligatoria de la solución.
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

  // Navega a la pantalla de detalle completo del ticket seleccionado.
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
      return _buildWorkerTicketsTab(context);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Verifica si la jefatura designó a este trabajador para registrar horas de servicio social.
    final canRegisterHours =
        ticketsViewModel.canUserManageSocialServiceHours(currentUser);
    final allAssigned = ticketsViewModel.allTickets;
    final activeAssigned =
        allAssigned.where((t) => !t.status.isClosed).toList();
    final closedAssigned = allAssigned.where((t) => t.status.isClosed).length;
    final freeLabs = _countFreeLabsCurrentSlot();

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Hola, ${_shortGreetingName()}',
            subtitle: 'Trabajador de la UDI',
            trailing: headerTrailing,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          // Tarjeta principal de bienvenida correspondiente al Frame 12 · Inicio · Trabajador UDI.
          const PocketHeroBannerCard(
            headline: 'Soluciones\nque suman.',
            subtitle: 'Organiza tu día\ny apoya al equipo.',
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
                  valueText:
                      PocketMetricTile.formatCount(activeAssigned.length),
                  label: 'Asignados',
                  onTap: () => onOpenModule?.call('worker_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(closedAssigned),
                  label: 'Resueltos',
                  onTap: () => onOpenModule?.call('worker_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(freeLabs),
                  label: 'Labs. libres',
                  onTap: () => onOpenModule?.call('lab_occupancy'),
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

          // Cuadrícula 2x2 de accesos rápidos (Frame 12); el primer acceso cambia a Speedtest si no tiene permiso de horas.
          Row(
            children: <Widget>[
              Expanded(
                child: PocketQuickAccessTile(
                  label: canRegisterHours ? 'Registrar horas' : 'Speedtest red',
                  iconAsset: 'assets/icons/clock_navy.png',
                  fallbackIcon: canRegisterHours
                      ? Icons.access_time_rounded
                      : Icons.speed_rounded,
                  highlighted: true,
                  onTap: () => onOpenModule?.call(
                    canRegisterHours ? 'social_hours' : 'speedtest',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Crear ticket',
                  iconAsset: 'assets/icons/plus_navy.png',
                  fallbackIcon: Icons.add_rounded,
                  onTap: () => onOpenModule?.call('worker_create_ticket'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Asignar ticket',
                  iconAsset: 'assets/icons/ticket_navy.png',
                  fallbackIcon: Icons.confirmation_number_outlined,
                  onTap: () {
                    if (activeAssigned.isNotEmpty) {
                      _showAssignSocialServiceSheet(
                        context,
                        activeAssigned.first,
                      );
                    } else {
                      onOpenModule?.call('worker_tickets');
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PocketQuickAccessTile(
                  label: 'Laboratorios',
                  iconAsset: 'assets/icons/lab_navy.png',
                  fallbackIcon: Icons.desktop_windows_outlined,
                  onTap: () => onOpenModule?.call('lab_occupancy'),
                ),
              ),
            ],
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
                onPressed: () => onOpenModule?.call('worker_tickets'),
                child: const Text('Ver todos'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (activeAssigned.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'No tienes tickets pendientes por atender.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else
            ...activeAssigned.take(4).map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () => _openTicketDetail(context, ticket),
                onAssignSocialService: () =>
                    _showAssignSocialServiceSheet(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }

  /// Construye la pestaña "Mis tickets" del trabajador con filtro por folio, laboratorio o equipo.
  Widget _buildWorkerTicketsTab(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Mis tickets',
            subtitle: 'Delega a servicio social o cierra con foto obligatoria.',
            onBack: onBackToHome,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C44) : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              onChanged: ticketsViewModel.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Filtrar por folio, laboratorio o equipo',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                prefixIcon: Padding(
                  padding: EdgeInsets.all(14),
                  child: PocketPngIcon(
                    assetPath: 'assets/icons/search.png',
                    fallbackIcon: Icons.search_rounded,
                    size: 22,
                  ),
                ),
              ),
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
                'No tienes tickets asignados en este momento.',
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
