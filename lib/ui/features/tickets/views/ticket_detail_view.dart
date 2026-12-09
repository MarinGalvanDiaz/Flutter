import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';
import 'close_ticket_modal.dart';

/// Pantalla de detalle del ticket en Pocket UDI (Frames `04 · Detalle del ticket`
/// y `20 · Detalle · Servicio social`) con operaciones CRUD (RF2), evidencias
/// fotográficas, línea de seguimiento y acciones por rol (cierre o solicitud de apoyo).
class TicketDetailView extends StatelessWidget {
  /// Crea una instancia de [TicketDetailView].
  const TicketDetailView({
    super.key,
    required this.ticketId,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final String ticketId;
  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  // Busca el ticket actualizado en el ViewModel para reflejar cualquier cambio en tiempo real.
  TicketModel? _findCurrentTicket() {
    for (final t in ticketsViewModel.allTickets) {
      if (t.id == ticketId) return t;
    }
    return null;
  }

  // Formatea la fecha de creación mostrando "Creado hoy" cuando corresponde al día actual.
  String _formatCreatedAt(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final timeStr = DateFormat('HH:mm').format(local);
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'Creado hoy, $timeStr';
    }
    return 'Creado ${DateFormat('dd/MM/yyyy').format(local)}, $timeStr';
  }

  // Muestra el diálogo modal para editar título, descripción y datos del equipo afectado.
  Future<void> _showEditDialog(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final titleCtrl = TextEditingController(text: ticket.title);
    final descCtrl = TextEditingController(text: ticket.description);
    final labCtrl = TextEditingController(text: ticket.laboratory ?? '');
    final equipCtrl = TextEditingController(text: ticket.equipmentCode ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Editar ${ticket.folio}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Título'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                if (ticket.type == TicketType.malFuncionamiento) ...<Widget>[
                  const SizedBox(height: 10),
                  TextField(
                    controller: labCtrl,
                    decoration: const InputDecoration(labelText: 'Laboratorio'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: equipCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Código de equipo'),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final ok = await ticketsViewModel.updateTicketDetails(
                  ticketId: ticket.id,
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  laboratory: labCtrl.text.trim(),
                  equipmentCode: equipCtrl.text.trim(),
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop(ok);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket actualizado correctamente.')),
      );
    }
  }

  // Solicita confirmación antes de eliminar permanentemente el ticket y regresar a la lista.
  Future<void> _confirmAndDelete(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Eliminar ticket'),
          content: Text(
            '¿Deseas eliminar permanentemente el ticket ${ticket.folio}? Esta acción no se puede deshacer.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: EscomTheme.outageAlertRed,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      final deleted = await ticketsViewModel.deleteTicket(ticket.id);
      if (deleted && context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  // Abre la hoja inferior para cerrar el ticket adjuntando fotografía obligatoria.
  Future<void> _openCloseTicketModal(
    BuildContext context,
    TicketModel ticket,
  ) async {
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

  // Muestra la hoja modal para que servicio social solicite colaboración técnica al personal UDI.
  Future<void> _openSupportRequestSheet(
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
                              label: 'Ticket #${ticket.folio}',
                              backgroundColor: EscomTheme.softBlue,
                              textColor: EscomTheme.escomBlue,
                            ),
                          ),
                        ),
                        const PocketMascotImage(width: 68, height: 84),
                      ],
                    ),
                    const SizedBox(height: 14),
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
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: EscomTheme.escomBlue,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'El personal recibirá tu solicitud. El ticket seguirá asignado a ti mientras colaboran.',
                            style: TextStyle(
                              fontSize: 14.5,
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ticketsViewModel,
      builder: (context, _) {
        final ticket = _findCurrentTicket();
        if (ticket == null) {
          return Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    PocketScreenHeader(
                      title: 'Detalle del ticket',
                      subtitle: 'El ticket ya no existe o fue eliminado.',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        // Solo la jefatura o el autor de un ticket aún abierto pueden editarlo o eliminarlo.
        final canEditOrDelete = currentUser.role == UserRole.jefeUdi ||
            (ticket.createdById == currentUser.id && !ticket.status.isClosed);
        final folioDisplay =
            ticket.folio.startsWith('#') ? ticket.folio : '#${ticket.folio}';
        final isHighPriority = ticket.helpRequested ||
            (ticket.type == TicketType.malFuncionamiento &&
                ticket.status == TicketStatus.abierto);

        final locationHeading = ticket.type == TicketType.perdidaCorreo
            ? 'Cuenta institucional · @alumno.ipn.mx'
            : <String>[
                if (ticket.laboratory != null &&
                    ticket.laboratory!.trim().isNotEmpty)
                  ticket.laboratory!.trim(),
                if (ticket.equipmentCode != null &&
                    ticket.equipmentCode!.trim().isNotEmpty)
                  ticket.equipmentCode!.trim(),
              ].join(' · ');

        final trackingTitle = ticket.status.isClosed
            ? 'Ticket cerrado con evidencia'
            : (ticket.assignedSocialServiceName != null
                ? 'En atención por servicio social'
                : (ticket.assignedWorkerName != null
                    ? 'Asignado a personal de la UDI'
                    : 'Reporte recibido'));

        final trackingSubtitle = ticket.status.isClosed
            ? 'Resuelto por ${ticket.closedByName ?? "personal UDI"}.${ticket.resolutionNotes != null && ticket.resolutionNotes!.isNotEmpty ? " ${ticket.resolutionNotes}" : ""}'
            : (ticket.assignedSocialServiceName != null
                ? 'Atendido por ${ticket.assignedSocialServiceName}${ticket.assignedWorkerName != null ? " (supervisa ${ticket.assignedWorkerName})" : ""}.'
                : (ticket.assignedWorkerName != null
                    ? 'Responsable asignado: ${ticket.assignedWorkerName}.'
                    : 'La UDI asignará a alguien para atenderlo.'));

        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      PocketScreenHeader(
                        title: 'Detalle del ticket',
                        subtitle:
                            '$folioDisplay · ${_formatCreatedAt(ticket.createdAt)}',
                        onBack: () => Navigator.of(context).pop(),
                        trailing: canEditOrDelete
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  IconButton(
                                    tooltip: 'Editar reporte',
                                    onPressed: () =>
                                        _showEditDialog(context, ticket),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: EscomTheme.escomBlue,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar reporte',
                                    onPressed: () =>
                                        _confirmAndDelete(context, ticket),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: EscomTheme.outageAlertRed,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      ),

                      // Píldoras de estado y prioridad junto a la mascota UDI (Frame 04 · Detalle del ticket).
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    PocketPillBadge(
                                      label: EscomTheme.shortStatusLabel(
                                        ticket.status,
                                      ),
                                      backgroundColor:
                                          EscomTheme.backgroundForStatus(
                                        ticket.status,
                                      ),
                                      textColor: EscomTheme.colorForStatus(
                                        ticket.status,
                                      ),
                                    ),
                                    PocketPillBadge(
                                      label: isHighPriority
                                          ? 'Prioridad alta'
                                          : 'Prioridad media',
                                      backgroundColor: isHighPriority
                                          ? EscomTheme.highPriorityBg
                                          : EscomTheme.softBlue,
                                      textColor: isHighPriority
                                          ? EscomTheme.ipnGuinda
                                          : EscomTheme.escomBlue,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  ticket.title,
                                  style: TextStyle(
                                    fontSize: 26,
                                    height: 1.28,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : EscomTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          const PocketMascotImage(width: 76, height: 90),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Tarjeta principal del reporte con ubicación, descripción, autor y nota de apoyo solicitado.
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color:
                              isDark ? const Color(0xFF111C44) : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              locationHeading.isEmpty
                                  ? ticket.type.label
                                  : locationHeading,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : EscomTheme.escomBlue,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              ticket.description,
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.38,
                                color: isDark
                                    ? EscomTheme.onNavyMuted
                                    : EscomTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Reportado por ${ticket.createdByName} (${ticket.createdByBoleta}) · ${ticket.createdByEmail}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: EscomTheme.textSecondary,
                              ),
                            ),
                            if (ticket.helpRequested) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: EscomTheme.highPriorityBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Apoyo solicitado: ${ticket.helpRequestNotes ?? "Requiere colaboración técnica"}',
                                  style: const TextStyle(
                                    color: EscomTheme.ipnGuinda,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Sección de evidencia fotográfica del problema (Frame 04 · Detalle del ticket).
                      if (ticket.problemPhotoBase64 != null &&
                          ticket.problemPhotoBase64!.isNotEmpty) ...<Widget>[
                        Text(
                          'Evidencia del problema',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : EscomTheme.escomBlue,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _EvidenceFileCard(
                          fileName:
                              '${(ticket.equipmentCode ?? "reporte").toLowerCase().replaceAll(" ", "-")}.jpg',
                          subtitle: 'Foto adjunta por el reportante',
                          base64Photo: ticket.problemPhotoBase64!,
                        ),
                        const SizedBox(height: 22),
                      ],

                      if (ticket.resolutionPhotoBase64 != null &&
                          ticket.resolutionPhotoBase64!.isNotEmpty) ...<Widget>[
                        Text(
                          'Evidencia de la solución',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : EscomTheme.escomBlue,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _EvidenceFileCard(
                          fileName: 'solucion-${ticket.folio.toLowerCase()}.jpg',
                          subtitle:
                              'Trabajo verificado · ${ticket.closedByName ?? "UDI ESCOM"}',
                          base64Photo: ticket.resolutionPhotoBase64!,
                        ),
                        const SizedBox(height: 22),
                      ],

                      // Línea de seguimiento con el estado actual y los responsables asignados.
                      Text(
                        'Seguimiento',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : EscomTheme.escomBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: ticket.status.isClosed
                                  ? EscomTheme.successGreen
                                  : EscomTheme.escomCyan,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  trackingTitle,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white
                                        : EscomTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  trackingSubtitle,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: EscomTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Acciones operativas según el rol cuando el ticket está abierto y sincronizado.
                      if (!ticket.status.isClosed &&
                          !ticket.isPendingOfflineSync) ...<Widget>[
                        if (currentUser.role == UserRole.jefeUdi) ...<Widget>[
                          PocketSoftBlueButton(
                            label: 'Auto-asignar a elemento UDI',
                            icon: Icons.bolt_rounded,
                            onPressed: () {
                              ticketsViewModel
                                  .autoAssignSingleTicket(ticket.id);
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (currentUser.role ==
                            UserRole.servicioSocial) ...<Widget>[
                          PocketSoftBlueButton(
                            label: 'Solicitar apoyo',
                            onPressed: () =>
                                _openSupportRequestSheet(context, ticket),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (currentUser.role.canCloseTickets) ...<Widget>[
                          ElevatedButton(
                            onPressed: () =>
                                _openCloseTicketModal(context, ticket),
                            child: const Text('Cerrar ticket con foto'),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],

                      PocketSoftBlueButton(
                        label: 'Volver a mis tickets',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Tarjeta reutilizable para mostrar el archivo de evidencia y la vista previa de la imagen decodificada.
class _EvidenceFileCard extends StatelessWidget {
  const _EvidenceFileCard({
    required this.fileName,
    required this.subtitle,
    required this.base64Photo,
  });

  final String fileName;
  final String subtitle;
  final String base64Photo;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111C44) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const PocketPngIcon(
                assetPath: 'assets/icons/file.png',
                fallbackIcon: Icons.insert_drive_file_outlined,
                size: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      fileName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : EscomTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: EscomTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              base64Decode(base64Photo),
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: EscomTheme.softBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Evidencia fotográfica registrada en el expediente',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EscomTheme.escomBlue,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
