import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/offline_sync_banner.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/create_report_view.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// Dedicated "Mis Reportes" menu for ESCOM Students (`alumno`):
/// - Displays the Global Internet Outage Banner whenever activated by Jefe UDI.
/// - Displays SQLite Offline Persistence queue & automatic sync status.
/// - Lists the student's reports with real-time search and quick navigation to
///   the dedicated "Levantar Reporte" menu.
class StudentHomeView extends StatelessWidget {
  /// Creates a [StudentHomeView].
  const StudentHomeView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.onNavigateToReportMenu,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final VoidCallback? onNavigateToReportMenu;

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

  @override
  Widget build(BuildContext context) {
    final tickets = ticketsViewModel.filteredTickets;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          InternetOutageBanner(alert: ticketsViewModel.systemAlert),
          OfflineSyncBanner(
            isOnline: ticketsViewModel.isOnline,
            pendingOfflineCount: ticketsViewModel.pendingOfflineReports.length,
            isSyncing: ticketsViewModel.isSyncingOffline,
            onSyncNow: () =>
                ticketsViewModel.syncOfflineReportsNow(currentUser),
            onToggleSimulatedOffline:
                ticketsViewModel.toggleSimulatedOfflineMode,
          ),

          // Quick access cards to lift Laboratory Equipment (PC 1-37 / Proyector / A/C) or Institutional Email report
          Row(
            children: <Widget>[
              Expanded(
                child: _QuickLaunchCard(
                  title: 'Falla en Laboratorio',
                  subtitle: 'PC (1-37), Proyector o A/C con foto',
                  icon: Icons.computer_rounded,
                  color: EscomTheme.escomBlue,
                  onTap: () => _openCreateReport(
                    context,
                    TicketType.malFuncionamiento,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickLaunchCard(
                  title: 'Pérdida de Correo',
                  subtitle: 'Recuperar acceso @alumno.ipn.mx',
                  icon: Icons.alternate_email_rounded,
                  color: EscomTheme.ipnGuinda,
                  onTap: () => _openCreateReport(
                    context,
                    TicketType.perdidaCorreo,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          const Text(
            'Mis Reportes Levantados',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Buscar por folio, laboratorio, PC o descripción...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),

          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (tickets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(26),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.note_add_outlined,
                      size: 40,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Aún no has levantado reportes. Usa el menú "Levantar Reporte" o las tarjetas superiores para comenzar.',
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
              );
            }),
        ],
      ),
    );
  }
}

class _QuickLaunchCard extends StatelessWidget {
  const _QuickLaunchCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
