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

/// Home view for ESCOM Students (`alumno`):
/// - Shows the Global Internet Outage Banner whenever the Jefe UDI activates it.
/// - Shows the SQLite Offline Persistence queue & automatic sync status.
/// - Provides 1-tap cards to create either report type:
///   1. Mal funcionamiento del equipo (description + optional photo)
///   2. Pérdida del correo institucional (direct email request only)
/// - Lists the student's reports with real-time search and status filtering.
class StudentHomeView extends StatelessWidget {
  /// Creates a [StudentHomeView].
  const StudentHomeView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  void _openCreateReport(BuildContext context, TicketType initialType) {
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
          // 1. Global Internet Outage Alert Banner (if activated by Jefe UDI)
          InternetOutageBanner(alert: ticketsViewModel.systemAlert),

          // 2. Offline Persistence & Auto-Upload Banner
          OfflineSyncBanner(
            isOnline: ticketsViewModel.isOnline,
            pendingOfflineCount: ticketsViewModel.pendingOfflineReports.length,
            isSyncing: ticketsViewModel.isSyncingOffline,
            onSyncNow: () =>
                ticketsViewModel.syncOfflineReportsNow(currentUser),
            onToggleSimulatedOffline:
                ticketsViewModel.toggleSimulatedOfflineMode,
          ),

          // 3. Quick Launch Cards for the 2 Report Types
          const Text(
            '¿Qué incidencia deseas reportar a la UDI?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _QuickLaunchCard(
                  title: 'Problema en Laboratorio / Equipo',
                  subtitle: 'Solicitar ayuda por equipo con falla (Foto + Desc)',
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
                  title: 'Pérdida de Correo Institucional',
                  subtitle: 'Reportar pérdida de acceso a @alumno.ipn.mx',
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
          const SizedBox(height: 14),

          // Live ESCOM Laboratories Occupancy Strip
          if (ticketsViewModel.laboratories.isNotEmpty) ...<Widget>[
            const Text(
              'Estado de Laboratorios ESCOM (En Tiempo Real)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ticketsViewModel.laboratories.map((lab) {
                  final color = lab.isOccupied
                      ? EscomTheme.outageAlertRed
                      : EscomTheme.successGreen;
                  return Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          lab.isOccupied
                              ? Icons.lock_clock_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 14,
                          color: color,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${lab.name.split(" - ").first}: ${lab.isOccupied ? "Ocupado (${lab.occupiedByGroup ?? "Grupo"})" : "Libre"}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 4. Student's Reports Section with Search & Filters (RF2)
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
              hintText: 'Buscar por folio, laboratorio o descripción...',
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
                      'Aún no has levantado reportes. Selecciona una de las dos opciones superiores para comenzar.',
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
