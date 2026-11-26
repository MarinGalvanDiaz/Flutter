import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Allows ESCOM students to lift a report of the two supported types:
/// 1. [TicketType.malFuncionamiento]: Description required + Optional photo of the problem.
/// 2. [TicketType.perdidaCorreo]: Direct institutional email request only.
///
/// Works seamlessly both online (PostgreSQL + Mailtrap notification to Student
/// and Jefe UDI) and offline (SQLite `pending_reports` queue with auto-upload).
class CreateReportView extends StatefulWidget {
  /// Creates a [CreateReportView].
  const CreateReportView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.initialType = TicketType.malFuncionamiento,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final TicketType initialType;

  @override
  State<CreateReportView> createState() => _CreateReportViewState();
}

class _CreateReportViewState extends State<CreateReportView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late TicketType _selectedType;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _equipmentController = TextEditingController();
  String _selectedLaboratory = 'Laboratorio 1 - Cómputo Básico';
  String? _problemPhotoBase64;
  String? _photoValidationError;

  static const List<String> _escomLabs = <String>[
    'Laboratorio 1 - Cómputo Básico',
    'Laboratorio 2 - Redes y Telecomunicaciones',
    'Laboratorio 3 - Sistemas Distribuidos',
    'Laboratorio 4 - Ingeniería de Software',
    'Laboratorio 5 - Electrónica y Arquitectura',
    'Sala CIC / Sala de Impresión UDI',
    'Biblioteca ESCOM - Área Digital',
  ];

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _equipmentController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(bool fromCamera) async {
    final encoded = fromCamera
        ? await widget.photoService.captureFromCamera()
        : await widget.photoService.pickFromGallery();
    if (encoded != null && mounted) {
      setState(() {
        _problemPhotoBase64 = encoded;
        _photoValidationError = null;
      });
    }
  }

  Future<void> _submitReport() async {
    if (_selectedType == TicketType.malFuncionamiento) {
      if (!_formKey.currentState!.validate()) return;
    }

    if (_problemPhotoBase64 == null || _problemPhotoBase64!.trim().isEmpty) {
      setState(() {
        _photoValidationError =
            'Obligatorio: Para levantar un ticket debes añadir una fotografía de evidencia.';
      });
      return;
    }

    final title = _selectedType == TicketType.perdidaCorreo
        ? 'Solicitud de Correo Institucional (@alumno.ipn.mx)'
        : (_titleController.text.trim().isNotEmpty
            ? _titleController.text.trim()
            : 'Mal funcionamiento en $_selectedLaboratory');

    final description = _selectedType == TicketType.perdidaCorreo
        ? 'Solicitud de correo institucional para ${widget.currentUser.fullName} (Boleta: ${widget.currentUser.identifier}).'
        : _descriptionController.text.trim();

    final ok = await widget.ticketsViewModel.createReport(
      creator: widget.currentUser,
      type: _selectedType,
      title: title,
      description: description,
      laboratory: _selectedType == TicketType.malFuncionamiento
          ? _selectedLaboratory
          : null,
      equipmentCode: _selectedType == TicketType.malFuncionamiento
          ? _equipmentController.text.trim()
          : null,
      problemPhotoBase64: _problemPhotoBase64,
    );

    if (ok && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = widget.ticketsViewModel.isOnline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Levantar Reporte • UDI ESCOM'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Show Global Internet Outage Banner if Jefe UDI activated it
                  InternetOutageBanner(
                    alert: widget.ticketsViewModel.systemAlert,
                  ),

                  // Offline Persistence Notice
                  if (!isOnline)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: EscomTheme.warningAmber.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Row(
                        children: <Widget>[
                          Icon(
                            Icons.save_outlined,
                            color: EscomTheme.warningAmber,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Sin conexión a internet: Tu reporte se guardará en la base de datos local SQLite y se subirá automáticamente en cuanto regrese la red.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF9A3412),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Step 1: Select Report Type (2 Options for ESCOM Student)
                  const Text(
                    '1. Selecciona el Tipo de Reporte',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _ReportTypeSelectorCard(
                          type: TicketType.malFuncionamiento,
                          icon: Icons.computer_rounded,
                          isSelected:
                              _selectedType == TicketType.malFuncionamiento,
                          onTap: () {
                            setState(() {
                              _selectedType = TicketType.malFuncionamiento;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ReportTypeSelectorCard(
                          type: TicketType.perdidaCorreo,
                          icon: Icons.alternate_email_rounded,
                          isSelected: _selectedType == TicketType.perdidaCorreo,
                          onTap: () {
                            setState(() {
                              _selectedType = TicketType.perdidaCorreo;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Conditional Body based on selected report type
                  if (_selectedType == TicketType.malFuncionamiento)
                    _buildMalFuncionamientoForm()
                  else
                    _buildPerdidaCorreoCard(),

                  const SizedBox(height: 20),

                  // Mailtrap & Offline Submission Button
                  ListenableBuilder(
                    listenable: widget.ticketsViewModel,
                    builder: (context, _) {
                      return ElevatedButton.icon(
                        onPressed: widget.ticketsViewModel.isLoading
                            ? null
                            : _submitReport,
                        icon: Icon(
                          isOnline
                              ? Icons.send_rounded
                              : Icons.cloud_download_rounded,
                        ),
                        label: Text(
                          isOnline
                              ? (_selectedType == TicketType.perdidaCorreo
                                  ? 'Solicitar Correo Institucional Ahora'
                                  : 'Enviar Reporte y Notificar por Mailtrap')
                              : 'Guardar Reporte en SQLite (Subida Automática)',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMalFuncionamientoForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                '2. Detalles del Mal Funcionamiento del Equipo',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectedLaboratory,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Laboratorio o Área de la ESCOM',
                  prefixIcon: Icon(Icons.meeting_room_outlined),
                ),
                items: _escomLabs
                    .map(
                      (lab) => DropdownMenuItem<String>(
                        value: lab,
                        child: Text(
                          lab,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedLaboratory = val);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _equipmentController,
                decoration: const InputDecoration(
                  labelText: 'Código / Número de Equipo (Ej. PC-14, Monitor-03)',
                  prefixIcon: Icon(Icons.desktop_windows_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Título Breve de la Falla',
                  hintText: 'Ej. No enciende CPU o sin salida de video',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 4) {
                    return 'Ingresa un título breve (mínimo 4 caracteres).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descripción del Problema (Obligatoria)',
                  hintText:
                      'Describe qué sucede con el equipo para que el personal de la UDI o servicio social lo atienda...',
                  alignLabelWithHint: true,
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 10) {
                    return 'Describe el problema con al menos 10 caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Mandatory Photo of the Problem / Evidence
              const Text(
                'Fotografía de Evidencia (* Obligatoria para levantar ticket)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Para levantar un ticket debes añadir una foto con la cámara o desde tu galería.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(true),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Cámara'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(false),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Galería'),
                    ),
                  ),
                ],
              ),
              if (_photoValidationError != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _photoValidationError!,
                  style: const TextStyle(
                    color: EscomTheme.outageAlertRed,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
              if (_problemPhotoBase64 != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: EscomTheme.escomCyan.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: EscomTheme.escomCyan.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          base64Decode(_problemPhotoBase64!),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.image_outlined,
                            size: 40,
                            color: EscomTheme.escomCyan,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Fotografía del problema adjuntada correctamente.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          setState(() => _problemPhotoBase64 = null);
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// "en caso del correo, podrán solicitar el correo institucional solamente"
  Widget _buildPerdidaCorreoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: EscomTheme.ipnGuinda.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.mark_email_unread_outlined,
                    color: EscomTheme.ipnGuinda,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Solicitud Directa de Correo Institucional',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'No requiere descripción de equipo ni fotografía.',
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
            const Divider(height: 28),
            const Text(
              'Se generará automáticamente tu solicitud ante la Unidad de Informática con los siguientes datos institucionales:',
              style: TextStyle(fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Alumno Solicitante:',
              value: widget.currentUser.fullName,
            ),
            _InfoRow(
              label: 'Número de Boleta:',
              value: widget.currentUser.identifier,
            ),
            _InfoRow(
              label: 'Correo Registrado:',
              value: widget.currentUser.email,
            ),
            const _InfoRow(
              label: 'Trámite:',
              value: 'Reposición / Recuperación de Correo @alumno.ipn.mx',
            ),
            const SizedBox(height: 14),
            const Text(
              'Fotografía de Credencial / Evidencia (* Obligatoria para levantar ticket)',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(true),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Cámara'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(false),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                  ),
                ),
              ],
            ),
            if (_problemPhotoBase64 != null) ...<Widget>[
              const SizedBox(height: 10),
              const Text(
                '✓ Fotografía adjuntada correctamente.',
                style: TextStyle(
                  color: EscomTheme.successGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
            if (_photoValidationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _photoValidationError!,
                style: const TextStyle(
                  color: EscomTheme.outageAlertRed,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.forward_to_inbox_rounded,
                    size: 18,
                    color: EscomTheme.escomBlue,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mailtrap enviará de recibido a tu correo y al Jefe de la UDI inmediatamente.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportTypeSelectorCard extends StatelessWidget {
  const _ReportTypeSelectorCard({
    required this.type,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final TicketType type;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = type == TicketType.perdidaCorreo
        ? EscomTheme.ipnGuinda
        : EscomTheme.escomBlue;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFCBD5E1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Icon(
                  icon,
                  color: isSelected ? activeColor : const Color(0xFF64748B),
                  size: 26,
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: activeColor,
                    size: 20,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              type.label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: isSelected ? activeColor : const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              type.helperText,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 145,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Color(0xFF475569),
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
