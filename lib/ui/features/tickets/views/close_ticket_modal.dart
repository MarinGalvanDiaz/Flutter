import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../config/app_env.dart';
import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Hoja modal inferior para cerrar tickets en Pocket UDI (Frame `06 · Cerrar ticket`):
/// - Encabezado `"Cerrar ticket"` con folio y resumen del reporte junto a la mascota UDI
/// - Campo para describir la `"Solución aplicada"`
/// - Caja punteada para `"Añadir foto de la solución"` (evidencia obligatoria)
/// - Aviso informativo `"Antes de cerrar"` y botón `"Confirmar cierre"`
class CloseTicketModal extends StatefulWidget {
  /// Crea una instancia de [CloseTicketModal].
  const CloseTicketModal({
    super.key,
    required this.ticket,
    required this.closer,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final TicketModel ticket;
  final UserModel closer;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  @override
  State<CloseTicketModal> createState() => _CloseTicketModalState();
}

class _CloseTicketModalState extends State<CloseTicketModal> {
  final TextEditingController _notesController = TextEditingController();
  String? _resolutionPhotoBase64;
  String? _validationError;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  // Captura o selecciona la fotografía de evidencia de solución y limpia cualquier error previo.
  Future<void> _capturePhoto(bool fromCamera) async {
    final photo = fromCamera
        ? await widget.photoService.captureFromCamera()
        : await widget.photoService.pickFromGallery();
    if (photo != null && mounted) {
      setState(() {
        _resolutionPhotoBase64 = photo;
        _validationError = null;
      });
    }
  }

  // Valida que exista evidencia fotográfica antes de ejecutar el cierre definitivo del ticket.
  Future<void> _confirmClose() async {
    if (_resolutionPhotoBase64 == null ||
        _resolutionPhotoBase64!.trim().isEmpty) {
      setState(() {
        _validationError =
            'Debes añadir una fotografía de la solución antes de cerrar el ticket.';
      });
      return;
    }

    final ok = await widget.ticketsViewModel.closeTicketWithPhoto(
      ticketId: widget.ticket.id,
      closer: widget.closer,
      resolutionPhotoBase64: _resolutionPhotoBase64!,
      resolutionNotes: _notesController.text.trim(),
    );

    if (ok && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  // Construye el subtítulo contextual con la cuenta institucional o el laboratorio y equipo reportado.
  String _ticketSubtitle() {
    if (widget.ticket.type == TicketType.perdidaCorreo) {
      return 'Cuenta institucional · ${widget.ticket.createdByName}';
    }
    return <String>[
      if (widget.ticket.laboratory != null &&
          widget.ticket.laboratory!.isNotEmpty)
        widget.ticket.laboratory!,
      if (widget.ticket.equipmentCode != null &&
          widget.ticket.equipmentCode!.isNotEmpty)
        widget.ticket.equipmentCode!,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final folio = widget.ticket.folio.startsWith('#')
        ? widget.ticket.folio
        : '#${widget.ticket.folio}';

    return Container(
      decoration: const BoxDecoration(
        color: EscomTheme.canvasGray,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PocketScreenHeader(
              title: 'Cerrar ticket',
              subtitle: '$folio · Evidencia de solución',
              onBack: () => Navigator.of(context).pop(false),
            ),

            // Tarjeta de resumen del ticket junto a la mascota UDI (Frame 06 · Cerrar ticket).
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
                          widget.ticket.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: EscomTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _ticketSubtitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: EscomTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const PocketMascotImage(width: 68, height: 82),
              ],
            ),
            const SizedBox(height: 18),

            const Text(
              'Solución aplicada',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: EscomTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText:
                    'Ej. Se reemplazó el cable de alimentación y se verificó el encendido del equipo.',
              ),
            ),
            const SizedBox(height: 18),

            PocketDashedPhotoBox(
              title: 'Añadir foto de la solución',
              subtitle: 'Cámara o galería · JPG, PNG',
              hasError: _validationError != null,
              onTapCamera: () => _capturePhoto(true),
              onTapGallery: () => _capturePhoto(false),
            ),

            if (_resolutionPhotoBase64 != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        base64Decode(_resolutionPhotoBase64!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.verified_rounded,
                          color: EscomTheme.successGreen,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'evidencia-solucion.jpg',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: EscomTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Fotografía validada para cierre',
                            style: TextStyle(
                              fontSize: 13,
                              color: EscomTheme.successGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          setState(() => _resolutionPhotoBase64 = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
            ],

            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _validationError!,
                style: const TextStyle(
                  color: EscomTheme.outageAlertRed,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Aviso informativo "Antes de cerrar" con los correos destinatarios (Frame 06 · Cerrar ticket).
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: EscomTheme.softBlue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Antes de cerrar',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: EscomTheme.escomBlue,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Confirma que el problema está resuelto. La fotografía es obligatoria.',
                    style: TextStyle(
                      fontSize: 14.5,
                      color: EscomTheme.escomBlue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Notificación por correo: ${widget.closer.email}, ${AppEnv.jefeUdiEmail} y ${widget.ticket.createdByEmail}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EscomTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: _confirmClose,
              child: const Text('Confirmar cierre'),
            ),
          ],
        ),
      ),
    );
  }
}
