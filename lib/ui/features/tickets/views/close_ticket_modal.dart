import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../config/app_env.dart';
import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Modal bottom sheet requiring a mandatory photo of the finished work to close
/// a report.
///
/// Usable by:
/// - Alumnos de Servicio Social (`servicio_social`)
/// - Trabajadores de la UDI (`trabajador_udi`)
/// - Jefe de la UDI (`jefe_udi`)
///
/// When closed, Mailtrap sends notifications to:
/// 1. The person closing the report (`closer.email`)
/// 2. The Jefe de la UDI (`AppEnv.jefeUdiEmail`)
/// 3. The Student who reported it (`ticket.createdByEmail`)
class CloseTicketModal extends StatefulWidget {
  /// Creates a [CloseTicketModal].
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

  Future<void> _confirmClose() async {
    if (_resolutionPhotoBase64 == null ||
        _resolutionPhotoBase64!.trim().isEmpty) {
      setState(() {
        _validationError =
            'Obligatorio: Debes añadir una foto del trabajo terminado antes de cerrar el ticket.';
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: EscomTheme.successGreen.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.task_alt_rounded,
                    color: EscomTheme.successGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Cerrar Reporte ${widget.ticket.folio}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'Requisito obligatorio: Foto del trabajo terminado',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Mandatory Photo Picker Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _resolutionPhotoBase64 != null
                    ? EscomTheme.successGreen.withValues(alpha: 0.08)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _validationError != null
                      ? EscomTheme.outageAlertRed
                      : (_resolutionPhotoBase64 != null
                          ? EscomTheme.successGreen
                          : const Color(0xFFCBD5E1)),
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        _resolutionPhotoBase64 != null
                            ? Icons.check_circle_rounded
                            : Icons.add_a_photo_outlined,
                        color: _resolutionPhotoBase64 != null
                            ? EscomTheme.successGreen
                            : EscomTheme.escomBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _resolutionPhotoBase64 != null
                              ? 'Evidencia fotográfica del trabajo terminado lista'
                              : '1. Captura o selecciona la foto del trabajo terminado (*)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _capturePhoto(true),
                          icon: const Icon(Icons.camera_alt_rounded, size: 18),
                          label: const Text('Tomar Foto'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _capturePhoto(false),
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            size: 18,
                          ),
                          label: const Text('Elegir de Galería'),
                        ),
                      ),
                    ],
                  ),
                  if (_resolutionPhotoBase64 != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            base64Decode(_resolutionPhotoBase64!),
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.verified_rounded,
                              color: EscomTheme.successGreen,
                              size: 40,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Fotografía validada y comprimida para expediente UDI.',
                            style: TextStyle(
                              fontSize: 12,
                              color: EscomTheme.successGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _validationError!,
                style: const TextStyle(
                  color: EscomTheme.outageAlertRed,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],

            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notas del trabajo realizado (Opcional)',
                hintText:
                    'Ej. Se reemplazó cable de red / Se restableció cuenta institucional...',
              ),
            ),
            const SizedBox(height: 14),

            // Mailtrap 3-recipient preview
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Icon(
                        Icons.outgoing_mail,
                        size: 18,
                        color: EscomTheme.escomBlue,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Notificación Automática Mailtrap (3 Destinatarios):',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Quien cierra: ${widget.closer.email}\n'
                    '• Jefe de la UDI: ${AppEnv.jefeUdiEmail}\n'
                    '• Alumno reportante: ${widget.ticket.createdByEmail}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: EscomTheme.successGreen,
              ),
              onPressed: _confirmClose,
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Cerrar Reporte y Enviar Correos Mailtrap'),
            ),
          ],
        ),
      ),
    );
  }
}
