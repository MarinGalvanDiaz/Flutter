import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';
import 'close_ticket_modal.dart';

/// Individual detailed view for a selected ticket (RF2).
///
/// Supports:
/// - Full inspection of metadata, status, problem photo, and resolution photo.
/// - Edit dialog (RF2 CRUD Update).
/// - Delete action with mandatory prior user confirmation dialog (RF2 CRUD Delete).
/// - Role-based assignment and closure actions.
class TicketDetailView extends StatelessWidget {
  /// Creates a [TicketDetailView].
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

  TicketModel? _findCurrentTicket() {
    for (final t in ticketsViewModel.allTickets) {
      if (t.id == ticketId) return t;
    }
    return null;
  }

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
          title: Text('Editar Reporte ${ticket.folio}'),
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
                        const InputDecoration(labelText: 'Código de Equipo'),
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
              child: const Text('Guardar Cambios'),
            ),
          ],
        );
      },
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reporte actualizado correctamente.')),
      );
    }
  }

  /// RF2 CRUD Delete: "borrado con confirmación previa del usuario para prevenir pérdidas accidentales"
  Future<void> _confirmAndDelete(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Confirmar Eliminación'),
          content: Text(
            '¿Estás seguro de que deseas eliminar permanentemente el reporte ${ticket.folio}? Esta acción no se puede deshacer.',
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
              child: const Text('Sí, Eliminar Reporte'),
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

  Future<void> _openCloseTicketModal(
    BuildContext context,
    TicketModel ticket,
  ) async {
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ticketsViewModel,
      builder: (context, _) {
        final ticket = _findCurrentTicket();
        if (ticket == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detalle de Reporte')),
            body: const Center(
              child: Text('El reporte ya no existe o fue eliminado.'),
            ),
          );
        }

        final statusColor = EscomTheme.colorForStatus(ticket.status);
        final canEditOrDelete = currentUser.role == UserRole.jefeUdi ||
            (ticket.createdById == currentUser.id && !ticket.status.isClosed);

        return Scaffold(
          appBar: AppBar(
            title: Text('Expediente ${ticket.folio}'),
            actions: <Widget>[
              if (canEditOrDelete) ...<Widget>[
                IconButton(
                  tooltip: 'Editar reporte',
                  onPressed: () => _showEditDialog(context, ticket),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Eliminar reporte con confirmación',
                  onPressed: () => _confirmAndDelete(context, ticket),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Header Status Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    ticket.folio,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                      color: EscomTheme.escomBlue,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      ticket.status.label,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                ticket.title,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                ticket.description,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Technical & Student Metadata
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Información Técnica y Asignación',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Divider(height: 20),
                              _DetailRow(
                                label: 'Categoría:',
                                value: ticket.type.label,
                              ),
                              _DetailRow(
                                label: 'Alumno Reportante:',
                                value:
                                    '${ticket.createdByName} (Boleta: ${ticket.createdByBoleta})',
                              ),
                              _DetailRow(
                                label: 'Correo del Alumno:',
                                value: ticket.createdByEmail,
                              ),
                              if (ticket.laboratory != null)
                                _DetailRow(
                                  label: 'Laboratorio / Sala:',
                                  value: ticket.laboratory!,
                                ),
                              if (ticket.equipmentCode != null)
                                _DetailRow(
                                  label: 'Código de Equipo:',
                                  value: ticket.equipmentCode!,
                                ),
                              _DetailRow(
                                label: 'Trabajador UDI:',
                                value:
                                    ticket.assignedWorkerName ?? 'Sin asignar',
                              ),
                              _DetailRow(
                                label: 'Servicio Social UDI:',
                                value: ticket.assignedSocialServiceName ??
                                    'Sin asignar',
                              ),
                              if (ticket.closedByName != null)
                                _DetailRow(
                                  label: 'Cerrado por:',
                                  value:
                                      '${ticket.closedByName} (${ticket.closedByEmail ?? ""})',
                                ),
                              if (ticket.resolutionNotes != null)
                                _DetailRow(
                                  label: 'Notas de Cierre:',
                                  value: ticket.resolutionNotes!,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Optional Problem Photo Card
                      if (ticket.problemPhotoBase64 != null &&
                          ticket.problemPhotoBase64!.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.photo_camera_back_outlined,
                                      color: EscomTheme.escomCyan,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Fotografía del Problema (Adjuntada por Alumno)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.memory(
                                    base64Decode(ticket.problemPhotoBase64!),
                                    height: 160,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      height: 100,
                                      color: const Color(0xFFE0F2FE),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'Evidencia fotográfica del problema registrada',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Mandatory Resolution Photo Card (when closed)
                      if (ticket.resolutionPhotoBase64 != null &&
                          ticket.resolutionPhotoBase64!.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.verified_rounded,
                                      color: EscomTheme.successGreen,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Evidencia Fotográfica del Trabajo Terminado',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: EscomTheme.successGreen,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.memory(
                                    base64Decode(ticket.resolutionPhotoBase64!),
                                    height: 160,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      height: 100,
                                      color: const Color(0xFFDCFCE7),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'Evidencia fotográfica del trabajo terminado verificada',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      const SizedBox(height: 16),

                      // Action Buttons for Staff/Social Service if ticket is still open
                      if (!ticket.status.isClosed &&
                          !ticket.isPendingOfflineSync) ...<Widget>[
                        if (currentUser.role == UserRole.jefeUdi) ...<Widget>[
                          ElevatedButton.icon(
                            onPressed: () {
                              ticketsViewModel
                                  .autoAssignSingleTicket(ticket.id);
                            },
                            icon: const Icon(Icons.bolt_rounded),
                            label: const Text(
                              'Mandar a los Elementos (Auto-Asignar por Menor Carga)',
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (currentUser.role.canCloseTickets)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: EscomTheme.successGreen,
                            ),
                            onPressed: () =>
                                _openCloseTicketModal(context, ticket),
                            icon: const Icon(Icons.add_a_photo_rounded),
                            label: const Text(
                              'Cerrar Reporte (Añadir Foto del Trabajo Terminado)',
                            ),
                          ),
                      ],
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
