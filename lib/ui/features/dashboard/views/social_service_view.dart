import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Vistas del módulo de servicio social (`servicio_social`) en Pocket UDI:
/// - Resumen de inicio cuando [isHomeOverview] es `true` (Frame `15 · Inicio · Servicio social`)
/// - Lista completa de tickets asignados cuando [isHomeOverview] es `false`
/// - Hoja modal para solicitar colaboración al personal UDI (Frame `17 · Solicitar apoyo`)
class SocialServiceView extends StatelessWidget {
  /// Crea una instancia de [SocialServiceView].
  const SocialServiceView({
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

  // Extrae el primer nombre del alumno para mostrar un saludo breve en el encabezado.
  String _shortGreetingName() {
    final parts = currentUser.fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : currentUser.fullName;
  }

  // Abre el modal de cierre de ticket, el cual exige adjuntar evidencia fotográfica de la solución.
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

  /// Muestra la hoja inferior `17 · Solicitar apoyo` para pedir colaboración a un trabajador de la UDI sin perder la asignación del ticket.
  Future<void> _showRequestHelpSheet(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final notesCtrl = TextEditingController();
    final workers = ticketsViewModel.workers;
    String selectedHelper = workers.isNotEmpty
        ? '${workers.first.fullName} · Trabajador UDI'
        : 'Personal de la UDI';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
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
                      title: 'Solicitar apoyo',
                      subtitle: 'Pide colaboración al personal de la UDI.',
                      onBack: () => Navigator.of(ctx).pop(),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: PocketPillBadge(
                              label: 'Ticket $folio',
                              backgroundColor: EscomTheme.softBlue,
                              textColor: EscomTheme.escomBlue,
                            ),
                          ),
                        ),
                        const PocketMascotImage(width: 68, height: 86),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Personal de apoyo',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: EscomTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (workers.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: selectedHelper,
                        isExpanded: true,
                        items: workers
                            .map(
                              (w) => DropdownMenuItem<String>(
                                value: '${w.fullName} · Trabajador UDI',
                                child: Text('${w.fullName} · Trabajador UDI'),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedHelper = val);
                          }
                        },
                      ),
                    const SizedBox(height: 16),
                    const Text(
                      '¿En qué necesitas ayuda?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: EscomTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText:
                            'Necesito apoyo para revisar la fuente de alimentación del equipo…',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: EscomTheme.softBlue,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Colaboración del equipo',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: EscomTheme.escomBlue,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'El personal recibirá tu solicitud. El ticket seguirá asignado a ti mientras colaboran.',
                            style: TextStyle(
                              fontSize: 15,
                              color: EscomTheme.escomBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (notesCtrl.text.trim().isEmpty) return;
                        final ok = await ticketsViewModel.requestHelpFromUdi(
                          ticketId: ticket.id,
                          requester: currentUser,
                          notes: '[$selectedHelper] ${notesCtrl.text.trim()}',
                        );
                        if (ctx.mounted && ok) {
                          Navigator.of(ctx).pop();
                        }
                      },
                      child: const Text('Enviar solicitud de apoyo'),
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

  // Redirige a la pantalla de detalle completo del ticket seleccionado.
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
    // Si no está en la vista general de inicio, renderiza la pestaña filtrable de tickets asignados.
    if (!isHomeOverview) {
      return _buildSocialTicketsTab(context);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allAssigned = ticketsViewModel.allTickets;
    final activeAssigned =
        allAssigned.where((t) => !t.status.isClosed).toList();
    final closedAssigned = allAssigned.where((t) => t.status.isClosed).length;
    final totalHours = ticketsViewModel.totalSocialServiceHours;
    // Omite los decimales cuando las horas acumuladas forman un número entero exacto.
    final hoursDisplay = (totalHours - totalHours.roundToDouble()).abs() < 0.01
        ? '${totalHours.round()} h'
        : '${totalHours.toStringAsFixed(1)} h';

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Hola, ${_shortGreetingName()}',
            subtitle: 'Alumno de servicio social',
            trailing: headerTrailing,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          // Tarjeta principal de bienvenida correspondiente al Frame 15 · Inicio · Servicio social.
          const PocketHeroBannerCard(
            headline: 'Tu apoyo\nhace equipo.',
            subtitle: 'Consulta tus tareas\ny horas de servicio.',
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
                  onTap: () => onOpenModule?.call('ss_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(closedAssigned),
                  label: 'Resueltos',
                  onTap: () => onOpenModule?.call('ss_tickets'),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: hoursDisplay,
                  label: 'Acumuladas',
                  onTap: () => onOpenModule?.call('ss_hours'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          PocketSoftBlueButton(
            label: 'Ver mis horas',
            onPressed: () => onOpenModule?.call('ss_hours'),
          ),
          const SizedBox(height: 22),

          Text(
            'Tickets asignados a ti',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 12),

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
                'No tienes tickets pendientes asignados en este momento.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else ...<Widget>[
            ...activeAssigned.take(3).map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () => _openTicketDetail(context, ticket),
                onRequestHelp: () => _showRequestHelpSheet(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
            const SizedBox(height: 8),

            // Tarjeta de acceso rápido para solicitar colaboración en el primer ticket activo.
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '¿Necesitas apoyo con el ticket?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : EscomTheme.escomBlue,
                    ),
                  ),
                  const SizedBox(height: 14),
                  PocketSoftBlueButton(
                    label: 'Solicitar apoyo',
                    onPressed: () =>
                        _showRequestHelpSheet(context, activeAssigned.first),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            ElevatedButton(
              onPressed: () => _openCloseModal(context, activeAssigned.first),
              child: const Text('Cerrar un ticket con foto'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Cada cierre requiere evidencia de la solución.',
              style: TextStyle(
                fontSize: 14.5,
                color: EscomTheme.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construye la pestaña secundaria "Mis tickets" con buscador y listado de asignaciones.
  Widget _buildSocialTicketsTab(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Mis tickets',
            subtitle: 'Solicita apoyo o cierra tus asignaciones con evidencia.',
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
                hintText: 'Buscar en mis tickets asignados',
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
                'No tienes tickets asignados con ese filtro.',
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
                onRequestHelp: () => _showRequestHelpSheet(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
