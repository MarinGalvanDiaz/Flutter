import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ticket_model.dart';
import '../../../domain/models/user_model.dart';
import '../theme/escom_theme.dart';
import 'pocket_udi_widgets.dart';

/// Displays an incidence report card matching the Pocket UDI Figma card design:
/// `#FOLIO` + Priority badge, bold title, location/category subtitle, status pill,
/// timestamp, and optional quick role actions.
class TicketCardWidget extends StatelessWidget {
  /// Creates a [TicketCardWidget].
  const TicketCardWidget({
    super.key,
    required this.ticket,
    required this.currentUserRole,
    required this.onTap,
    this.onAutoAssignWorker,
    this.onManualAssignWorker,
    this.onAssignSocialService,
    this.onRequestHelp,
    this.onCloseTicket,
    this.showRoleActions = true,
  });

  final TicketModel ticket;
  final UserRole currentUserRole;
  final VoidCallback onTap;
  final VoidCallback? onAutoAssignWorker;
  final VoidCallback? onManualAssignWorker;
  final VoidCallback? onAssignSocialService;
  final VoidCallback? onRequestHelp;
  final VoidCallback? onCloseTicket;
  final bool showRoleActions;

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final local = dt.toLocal();
    final timeStr = DateFormat('HH:mm').format(local);
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'Hoy · $timeStr';
    }
    return '${DateFormat('dd/MM').format(local)} · $timeStr';
  }

  String _buildLocationSubtitle() {
    if (ticket.type == TicketType.perdidaCorreo) {
      return 'Cuenta institucional · ${ticket.createdByName}';
    }
    final parts = <String>[];
    if (ticket.laboratory != null && ticket.laboratory!.trim().isNotEmpty) {
      parts.add(ticket.laboratory!.trim());
    }
    if (ticket.equipmentCode != null &&
        ticket.equipmentCode!.trim().isNotEmpty) {
      parts.add(ticket.equipmentCode!.trim());
    }
    if (parts.isEmpty) {
      return ticket.createdByName;
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHighPriority = ticket.helpRequested ||
        (ticket.type == TicketType.malFuncionamiento &&
            ticket.status == TicketStatus.abierto);
    final priorityLabel = ticket.status.isClosed
        ? 'Baja'
        : (isHighPriority ? 'Alta' : 'Media');
    final priorityBg =
        isHighPriority ? EscomTheme.highPriorityBg : EscomTheme.softBlue;
    final priorityFg =
        isHighPriority ? EscomTheme.ipnGuinda : EscomTheme.escomBlue;

    final folioDisplay =
        ticket.folio.startsWith('#') ? ticket.folio : '#${ticket.folio}';

    final hasActions = showRoleActions &&
        !ticket.status.isClosed &&
        !ticket.isPendingOfflineSync &&
        ((currentUserRole == UserRole.jefeUdi &&
                (onAutoAssignWorker != null || onManualAssignWorker != null)) ||
            (currentUserRole.canAssignSocialService &&
                onAssignSocialService != null) ||
            (currentUserRole == UserRole.servicioSocial &&
                onRequestHelp != null) ||
            (currentUserRole.canCloseTickets && onCloseTicket != null));

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: isDark ? const Color(0xFF111C44) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Top Row: #Folio (+ offline tag) and Priority Pill
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            folioDisplay,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? EscomTheme.onNavyMuted
                                  : EscomTheme.textSecondary,
                            ),
                          ),
                          if (ticket.isPendingOfflineSync)
                            const PocketPillBadge(
                              label: 'SQLite Offline',
                              backgroundColor: EscomTheme.warningBg,
                              textColor: EscomTheme.warningAmber,
                            ),
                          if (ticket.helpRequested)
                            const PocketPillBadge(
                              label: 'Solicita apoyo',
                              backgroundColor: EscomTheme.highPriorityBg,
                              textColor: EscomTheme.ipnGuinda,
                            ),
                        ],
                      ),
                    ),
                    PocketPillBadge(
                      label: priorityLabel,
                      backgroundColor: priorityBg,
                      textColor: priorityFg,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Title
                Text(
                  ticket.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.26,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : EscomTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),

                // Location / Account subtitle
                Text(
                  _buildLocationSubtitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: isDark
                        ? EscomTheme.onNavyMuted
                        : EscomTheme.textSecondary,
                  ),
                ),

                if (ticket.assignedWorkerName != null ||
                    ticket.assignedSocialServiceName != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    <String>[
                      if (ticket.assignedWorkerName != null)
                        'UDI: ${ticket.assignedWorkerName}',
                      if (ticket.assignedSocialServiceName != null)
                        'S.S.: ${ticket.assignedSocialServiceName}',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? EscomTheme.onNavyTag
                          : EscomTheme.escomCyan,
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Bottom Row: Status Pill & Timestamp
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    PocketPillBadge(
                      label: EscomTheme.shortStatusLabel(ticket.status),
                      backgroundColor:
                          EscomTheme.backgroundForStatus(ticket.status),
                      textColor: EscomTheme.colorForStatus(ticket.status),
                    ),
                    Text(
                      _formatTimestamp(ticket.createdAt),
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? EscomTheme.onNavyMuted
                            : EscomTheme.textSecondary,
                      ),
                    ),
                  ],
                ),

                // Optional Quick Actions for Staff & Social Service
                if (hasActions) ...<Widget>[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: EscomTheme.fieldBorder),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (currentUserRole == UserRole.jefeUdi) ...<Widget>[
                        if (onAutoAssignWorker != null)
                          _CardActionChip(
                            label: 'Auto-asignar',
                            icon: Icons.bolt_rounded,
                            backgroundColor: EscomTheme.softBlue,
                            textColor: EscomTheme.escomBlue,
                            onTap: onAutoAssignWorker!,
                          ),
                        if (onManualAssignWorker != null)
                          _CardActionChip(
                            label: 'Asignar trabajador',
                            icon: Icons.person_add_alt_1_rounded,
                            backgroundColor: EscomTheme.softBlue,
                            textColor: EscomTheme.escomBlue,
                            onTap: onManualAssignWorker!,
                          ),
                      ],
                      if (currentUserRole.canAssignSocialService &&
                          onAssignSocialService != null)
                        _CardActionChip(
                          label: 'Delegar S. Social',
                          icon: Icons.supervisor_account_rounded,
                          backgroundColor: EscomTheme.softBlue,
                          textColor: EscomTheme.escomBlue,
                          onTap: onAssignSocialService!,
                        ),
                      if (currentUserRole == UserRole.servicioSocial &&
                          onRequestHelp != null)
                        _CardActionChip(
                          label: 'Solicitar apoyo',
                          icon: Icons.support_agent_rounded,
                          backgroundColor: EscomTheme.softBlue,
                          textColor: EscomTheme.escomBlue,
                          onTap: onRequestHelp!,
                        ),
                      if (currentUserRole.canCloseTickets &&
                          onCloseTicket != null)
                        _CardActionChip(
                          label: 'Cerrar con foto',
                          icon: Icons.photo_camera_outlined,
                          backgroundColor: EscomTheme.escomCyan,
                          textColor: Colors.white,
                          onTap: onCloseTicket!,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardActionChip extends StatelessWidget {
  const _CardActionChip({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: textColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
