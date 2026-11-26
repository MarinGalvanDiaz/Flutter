import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ticket_model.dart';
import '../../../domain/models/user_model.dart';
import '../theme/escom_theme.dart';

/// Displays an incidence report card with status badge, category icon,
/// assignment chain, offline sync badge, and quick action buttons per user role.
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
  });

  final TicketModel ticket;
  final UserRole currentUserRole;
  final VoidCallback onTap;
  final VoidCallback? onAutoAssignWorker;
  final VoidCallback? onManualAssignWorker;
  final VoidCallback? onAssignSocialService;
  final VoidCallback? onRequestHelp;
  final VoidCallback? onCloseTicket;

  @override
  Widget build(BuildContext context) {
    final statusColor = EscomTheme.colorForStatus(ticket.status);
    final isEmailLoss = ticket.type == TicketType.perdidaCorreo;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Top Row: Folio, Offline Queue Badge, Status Chip
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: EscomTheme.escomBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          ticket.folio,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: EscomTheme.escomBlue,
                          ),
                        ),
                      ),
                      if (ticket.isPendingOfflineSync) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: EscomTheme.warningAmber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.cloud_upload_outlined,
                                size: 13,
                                color: EscomTheme.warningAmber,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Guardado en SQLite (Pendiente de red)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: EscomTheme.warningAmber,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      ticket.status.label,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Title and Type Icon
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isEmailLoss
                          ? EscomTheme.ipnGuinda.withValues(alpha: 0.1)
                          : EscomTheme.escomCyan.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isEmailLoss
                          ? Icons.alternate_email_rounded
                          : Icons.computer_rounded,
                      color: isEmailLoss
                          ? EscomTheme.ipnGuinda
                          : EscomTheme.escomCyan,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          ticket.type.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isEmailLoss
                                ? EscomTheme.ipnGuinda
                                : EscomTheme.escomCyan,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ticket.title,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ticket.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.color
                                ?.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Metadata Chips: Student, Lab/Equipment, Photos, Assignments
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  _MetaChip(
                    icon: Icons.person_outline_rounded,
                    label:
                        '${ticket.createdByName} (${ticket.createdByBoleta})',
                  ),
                  if (ticket.laboratory != null &&
                      ticket.laboratory!.isNotEmpty)
                    _MetaChip(
                      icon: Icons.meeting_room_outlined,
                      label:
                          '${ticket.laboratory}${ticket.equipmentCode != null ? " • ${ticket.equipmentCode}" : ""}',
                    ),
                  if (ticket.problemPhotoBase64 != null &&
                      ticket.problemPhotoBase64!.isNotEmpty)
                    const _MetaChip(
                      icon: Icons.photo_camera_back_outlined,
                      label: 'Foto del problema',
                      color: EscomTheme.escomCyan,
                    ),
                  if (ticket.assignedWorkerName != null)
                    _MetaChip(
                      icon: Icons.engineering_outlined,
                      label: 'UDI: ${ticket.assignedWorkerName}',
                      color: EscomTheme.escomBlue,
                    ),
                  if (ticket.assignedSocialServiceName != null)
                    _MetaChip(
                      icon: Icons.school_outlined,
                      label: 'S. Social: ${ticket.assignedSocialServiceName}',
                      color: const Color(0xFF0D9488),
                    ),
                  if (ticket.resolutionPhotoBase64 != null &&
                      ticket.resolutionPhotoBase64!.isNotEmpty)
                    const _MetaChip(
                      icon: Icons.verified_rounded,
                      label: 'Evidencia de cierre adjunta',
                      color: EscomTheme.successGreen,
                    ),
                  if (ticket.helpRequested)
                    _MetaChip(
                      icon: Icons.support_agent_rounded,
                      label:
                          'Solicita Ayuda UDI: ${ticket.helpRequestNotes ?? "Requiere apoyo técnico"}',
                      color: EscomTheme.outageAlertRed,
                    ),
                ],
              ),

              // Quick Role Actions for non-closed tickets (<= 3 taps per RNF1)
              if (!ticket.status.isClosed &&
                  !ticket.isPendingOfflineSync) ...<Widget>[
                const Divider(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    // Jefe de la UDI actions: Auto-assign button & Manual assign
                    if (currentUserRole == UserRole.jefeUdi) ...<Widget>[
                      if (onAutoAssignWorker != null)
                        FilledButton.tonalIcon(
                          onPressed: onAutoAssignWorker,
                          icon: const Icon(Icons.bolt_rounded, size: 17),
                          label: const Text('Mandar a elemento (Auto)'),
                        ),
                      if (onManualAssignWorker != null)
                        OutlinedButton.icon(
                          onPressed: onManualAssignWorker,
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 16,
                          ),
                          label: const Text('Asignar a Trabajador'),
                        ),
                    ],

                    // Trabajador UDI (and Jefe) action: Delegate to Servicio Social
                    if (currentUserRole.canAssignSocialService &&
                        onAssignSocialService != null)
                      OutlinedButton.icon(
                        onPressed: onAssignSocialService,
                        icon: const Icon(
                          Icons.supervisor_account_rounded,
                          size: 17,
                        ),
                        label: const Text('Asignar a Servicio Social'),
                      ),

                    // Servicio Social action: Request help from other UDI personnel
                    if (currentUserRole == UserRole.servicioSocial &&
                        onRequestHelp != null)
                      OutlinedButton.icon(
                        onPressed: onRequestHelp,
                        icon: const Icon(
                          Icons.help_outline_rounded,
                          size: 17,
                        ),
                        label: const Text('Solicitar Ayuda UDI'),
                      ),

                    // Trabajadores, Servicio Social, and Jefe can close with mandatory photo
                    if (currentUserRole.canCloseTickets &&
                        onCloseTicket != null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: EscomTheme.successGreen,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: onCloseTicket,
                        icon: const Icon(Icons.add_a_photo_rounded, size: 16),
                        label: const Text('Cerrar con foto'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? const Color(0xFF475569);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13.5, color: effectiveColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: effectiveColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
