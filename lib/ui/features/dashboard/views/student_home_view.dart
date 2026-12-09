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
import '../../tickets/views/create_report_view.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Vistas del módulo para alumnos ESCOM en Pocket UDI:
/// - Pantalla principal con métricas y acceso rápido a reportes cuando [isHomeOverview] es `true` (Frame `02 · Inicio · Alumno ESCOM`)
/// - Listado filtrable de seguimiento cuando [isHomeOverview] es `false` (Frame `03 · Mis tickets`)
class StudentHomeView extends StatelessWidget {
  /// Crea una instancia de [StudentHomeView].
  const StudentHomeView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.onNavigateToReportMenu,
    this.onNavigateToTicketsTab,
    this.onBackToHome,
    this.headerTrailing,
    this.isHomeOverview = true,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final VoidCallback? onNavigateToReportMenu;
  final VoidCallback? onNavigateToTicketsTab;
  final VoidCallback? onBackToHome;
  final Widget? headerTrailing;
  final bool isHomeOverview;

  // Extrae el primer nombre del alumno para personalizar el saludo del encabezado.
  String _shortGreetingName() {
    final parts = currentUser.fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : currentUser.fullName;
  }

  // Redirige al menú de reporte si hay navegación delegada y el tipo es falla de equipo; de lo contrario abre el formulario directamente.
  void _openCreateReport(BuildContext context, TicketType initialType) {
    if (onNavigateToReportMenu != null &&
        initialType == TicketType.malFuncionamiento) {
      onNavigateToReportMenu!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => CreateReportView(
          currentUser: currentUser,
          ticketsViewModel: ticketsViewModel,
          photoService: photoService,
          initialType: initialType,
        ),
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
      return _buildMisTicketsTab(context);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allTickets = ticketsViewModel.allTickets;
    final recentTickets = allTickets.take(3).toList();

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Hola, ${_shortGreetingName()}',
            subtitle: 'Alumno de ESCOM',
            trailing: headerTrailing,
          ),

          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          // Muestra el banner de sincronización en la parte superior cuando no hay red o existen reportes pendientes en SQLite.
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

          // Tarjeta principal con la mascota UDI correspondiente al Frame 02 · Inicio · Alumno ESCOM.
          const PocketHeroBannerCard(
            headline: '¿Algo no\nfunciona?',
            subtitle: 'Reporta un problema.\nLa UDI te ayuda.',
          ),
          const SizedBox(height: 24),

          Text(
            'Resumen de tus tickets',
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
                  onTap: onNavigateToTicketsTab,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(
                    ticketsViewModel.inProgressTicketsCount,
                  ),
                  label: 'En proceso',
                  onTap: onNavigateToTicketsTab,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: PocketMetricTile(
                  valueText: PocketMetricTile.formatCount(
                    ticketsViewModel.closedTicketsCount,
                  ),
                  label: 'Cerrados',
                  onTap: onNavigateToTicketsTab,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          ElevatedButton(
            onPressed: () =>
                _openCreateReport(context, TicketType.malFuncionamiento),
            child: const Text('Crear un ticket'),
          ),
          const SizedBox(height: 22),

          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Actividad reciente',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : EscomTheme.escomBlue,
                  ),
                ),
              ),
              if (onNavigateToTicketsTab != null && allTickets.length > 2)
                TextButton(
                  onPressed: onNavigateToTicketsTab,
                  child: const Text('Ver todos'),
                ),
            ],
          ),
          const SizedBox(height: 10),

          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (recentTickets.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'Aún no has creado tickets. Presiona "Crear un ticket" para enviar tu primer reporte.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else
            ...recentTickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                showRoleActions: false,
                onTap: () => _openTicketDetail(context, ticket),
              );
            }),

          const SizedBox(height: 14),
          Text(
            '¿Qué puedes reportar?',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _openCreateReport(context, TicketType.perdidaCorreo),
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Equipos de laboratorio (PC 1–37, Proyector, A/C) y acceso a tu correo institucional.',
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.35,
                  color: EscomTheme.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Cuando hay conexión y no existen pendientes, mantiene visible el control de sincronización al final de la vista.
          if (ticketsViewModel.isOnline &&
              ticketsViewModel.pendingOfflineReports.isEmpty)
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
        ],
      ),
    );
  }

  /// Construye la pestaña "Mis tickets" (Frame `03 · Mis tickets`) con búsqueda por texto y filtros por estado.
  Widget _buildMisTicketsTab(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tickets = ticketsViewModel.filteredTickets;
    final selectedStatus = ticketsViewModel.selectedStatusFilter;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
        children: <Widget>[
          PocketScreenHeader(
            title: 'Mis tickets',
            subtitle: 'Consulta el avance de tus solicitudes.',
            onBack: onBackToHome,
          ),

          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C44) : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              onChanged: ticketsViewModel.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Buscar por título o número',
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
          const SizedBox(height: 14),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                PocketFilterPill(
                  label: 'Todos',
                  selected: selectedStatus == null,
                  onTap: () => ticketsViewModel.setStatusFilter(null),
                ),
                const SizedBox(width: 8),
                PocketFilterPill(
                  label: 'Abiertos',
                  selected: selectedStatus == TicketStatus.abierto,
                  onTap: () => ticketsViewModel.setStatusFilter(
                    selectedStatus == TicketStatus.abierto
                        ? null
                        : TicketStatus.abierto,
                  ),
                ),
                const SizedBox(width: 8),
                // Agrupa los estados intermedios de asignación y atención bajo la categoría "En proceso".
                PocketFilterPill(
                  label: 'En proceso',
                  selected: selectedStatus == TicketStatus.asignadoTrabajador ||
                      selectedStatus == TicketStatus.asignadoServicio ||
                      selectedStatus == TicketStatus.enProceso,
                  onTap: () => ticketsViewModel.setStatusFilter(
                    selectedStatus == TicketStatus.enProceso
                        ? null
                        : TicketStatus.enProceso,
                  ),
                ),
                const SizedBox(width: 8),
                PocketFilterPill(
                  label: 'Cerrados',
                  selected: selectedStatus == TicketStatus.cerrado,
                  onTap: () => ticketsViewModel.setStatusFilter(
                    selectedStatus == TicketStatus.cerrado
                        ? null
                        : TicketStatus.cerrado,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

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
                'No se encontraron tickets con ese filtro.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EscomTheme.textSecondary),
              ),
            )
          else
            ...tickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                showRoleActions: false,
                onTap: () => _openTicketDetail(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
