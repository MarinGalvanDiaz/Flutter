import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Equipment target types inside each of the 12 ESCOM laboratories.
enum LabTargetKind {
  pc('PC', 'Computadora (PC 1 - 37)', Icons.computer_rounded),
  proyector('Proyector', 'Proyector', Icons.videocam_outlined),
  aireAcondicionado('A/C', 'Aire Acondicionado (A/C)', Icons.ac_unit_rounded);

  const LabTargetKind(this.codePrefix, this.label, this.icon);

  final String codePrefix;
  final String label;
  final IconData icon;
}

/// Allows ESCOM students and UDI workers to lift a report:
/// 1. [TicketType.malFuncionamiento]:
///    - Selects 1 of the 12 official ESCOM laboratories (`1104` .. `4013`).
///    - Selects either a PC number (`PC-01` .. `PC-37`), `Proyector`, or `A/C`.
///    - Detects and blocks duplicate active reports for the same laboratory + equipment.
///    - Requires description + mandatory photo evidence.
/// 2. [TicketType.perdidaCorreo]: Direct institutional email request + mandatory photo.
class CreateReportView extends StatefulWidget {
  /// Creates a [CreateReportView].
  const CreateReportView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.initialType = TicketType.malFuncionamiento,
    this.embeddedInMenu = false,
    this.onReportCreated,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final TicketType initialType;
  final bool embeddedInMenu;
  final VoidCallback? onReportCreated;

  @override
  State<CreateReportView> createState() => _CreateReportViewState();
}

class _CreateReportViewState extends State<CreateReportView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late TicketType _selectedType;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  String _selectedLaboratory = EscomCatalog.laboratoryLabels.first;
  LabTargetKind _selectedTargetKind = LabTargetKind.pc;
  int _selectedPcNumber = 1;

  TicketModel? _duplicateActiveTicket;
  bool _checkingDuplicate = false;

  String? _problemPhotoBase64;
  String? _photoValidationError;

  String get _resolvedEquipmentCode {
    switch (_selectedTargetKind) {
      case LabTargetKind.pc:
        return EscomCatalog.pcCode(_selectedPcNumber);
      case LabTargetKind.proyector:
        return 'Proyector';
      case LabTargetKind.aireAcondicionado:
        return 'A/C';
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _checkDuplicateSelection();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _checkDuplicateSelection() async {
    if (_selectedType != TicketType.malFuncionamiento) {
      if (mounted) {
        setState(() {
          _duplicateActiveTicket = null;
          _checkingDuplicate = false;
        });
      }
      return;
    }

    final lab = _selectedLaboratory;
    final equip = _resolvedEquipmentCode;
    setState(() => _checkingDuplicate = true);

    final dup = await widget.ticketsViewModel.checkActiveDuplicate(
      laboratory: lab,
      equipmentCode: equip,
    );

    if (!mounted) return;
    if (lab == _selectedLaboratory && equip == _resolvedEquipmentCode) {
      setState(() {
        _duplicateActiveTicket = dup;
        _checkingDuplicate = false;
      });
    }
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

      // Re-verify duplicate right before submitting
      final dup = await widget.ticketsViewModel.checkActiveDuplicate(
        laboratory: _selectedLaboratory,
        equipmentCode: _resolvedEquipmentCode,
      );
      if (dup != null) {
        if (mounted) {
          setState(() => _duplicateActiveTicket = dup);
        }
        return;
      }
    }

    if (_problemPhotoBase64 == null || _problemPhotoBase64!.trim().isEmpty) {
      setState(() {
        _photoValidationError =
            'Obligatorio: Para levantar un ticket debes añadir una fotografía de evidencia.';
      });
      return;
    }

    final equip = _resolvedEquipmentCode;
    final title = _selectedType == TicketType.perdidaCorreo
        ? 'Solicitud de Correo Institucional (@alumno.ipn.mx)'
        : (_titleController.text.trim().isNotEmpty
            ? _titleController.text.trim()
            : 'Falla en $equip ($_selectedLaboratory)');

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
      equipmentCode:
          _selectedType == TicketType.malFuncionamiento ? equip : null,
      problemPhotoBase64: _problemPhotoBase64,
    );

    if (ok && mounted) {
      _titleController.clear();
      _descriptionController.clear();
      setState(() {
        _problemPhotoBase64 = null;
        _photoValidationError = null;
      });
      await _checkDuplicateSelection();
      if (!mounted) return;
      if (widget.embeddedInMenu) {
        widget.onReportCreated?.call();
      } else {
        Navigator.of(context).pop(true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = widget.ticketsViewModel.isOnline;
    final hasBlockingDuplicate =
        _selectedType == TicketType.malFuncionamiento &&
            _duplicateActiveTicket != null;

    final bodyContent = SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              InternetOutageBanner(
                alert: widget.ticketsViewModel.systemAlert,
              ),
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
                          'Sin conexión a internet: Tu reporte se guardará en SQLite local y se subirá automáticamente en cuanto regrese la red.',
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
                        _checkDuplicateSelection();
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
                          _duplicateActiveTicket = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (_selectedType == TicketType.malFuncionamiento)
                _buildMalFuncionamientoForm()
              else
                _buildPerdidaCorreoCard(),

              const SizedBox(height: 20),

              ListenableBuilder(
                listenable: widget.ticketsViewModel,
                builder: (context, _) {
                  return ElevatedButton.icon(
                    onPressed: (widget.ticketsViewModel.isLoading ||
                            hasBlockingDuplicate ||
                            _checkingDuplicate)
                        ? null
                        : _submitReport,
                    icon: Icon(
                      hasBlockingDuplicate
                          ? Icons.block_rounded
                          : (isOnline
                              ? Icons.send_rounded
                              : Icons.cloud_download_rounded),
                    ),
                    label: Text(
                      hasBlockingDuplicate
                          ? 'Envío Bloqueado: Equipo ya tiene reporte activo'
                          : (isOnline
                              ? (_selectedType == TicketType.perdidaCorreo
                                  ? 'Solicitar Correo Institucional Ahora'
                                  : 'Enviar Reporte ($_resolvedEquipmentCode)')
                              : 'Guardar Reporte en SQLite (Subida Automática)'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.embeddedInMenu) {
      return bodyContent;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Levantar Reporte • UDI ESCOM'),
      ),
      body: SafeArea(child: bodyContent),
    );
  }

  Widget _buildMalFuncionamientoForm() {
    final dup = _duplicateActiveTicket;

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
                '2. Laboratorio y Equipo Afectado (PC 1-37 / Proyector / A/C)',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),

              // Official 12 ESCOM Laboratories Dropdown
              DropdownButtonFormField<String>(
                key: ValueKey<String>(_selectedLaboratory),
                initialValue: _selectedLaboratory,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Laboratorio Oficial ESCOM (12 Laboratorios)',
                  prefixIcon: Icon(Icons.meeting_room_outlined),
                ),
                items: EscomCatalog.laboratoryLabels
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
                    _checkDuplicateSelection();
                  }
                },
              ),
              const SizedBox(height: 16),

              // Target Kind Selector: PC (1..37) | Proyector | A/C
              const Text(
                'Selecciona el Elemento del Laboratorio:',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: LabTargetKind.values.map((kind) {
                  final selected = _selectedTargetKind == kind;
                  return ChoiceChip(
                    avatar: Icon(
                      kind.icon,
                      size: 18,
                      color: selected ? Colors.white : EscomTheme.escomBlue,
                    ),
                    label: Text(kind.label),
                    selected: selected,
                    selectedColor: EscomTheme.escomBlue,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF1E293B),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedTargetKind = kind);
                      _checkDuplicateSelection();
                    },
                  );
                }).toList(),
              ),

              // If PC is chosen, show interactive PC 1..37 picker
              if (_selectedTargetKind == LabTargetKind.pc) ...<Widget>[
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  key: ValueKey<int>(_selectedPcNumber),
                  initialValue: _selectedPcNumber,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Número de Computadora (37 PCs por Laboratorio)',
                    prefixIcon: Icon(Icons.desktop_windows_outlined),
                  ),
                  items: List<DropdownMenuItem<int>>.generate(
                    EscomCatalog.pcsPerLaboratory,
                    (index) {
                      final num = index + 1;
                      final code = EscomCatalog.pcCode(num);
                      return DropdownMenuItem<int>(
                        value: num,
                        child: Text('Computadora $code (Equipo #$num de 37)'),
                      );
                    },
                  ),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedPcNumber = val);
                      _checkDuplicateSelection();
                    }
                  },
                ),
              ],

              const SizedBox(height: 12),

              // Real-time Duplicate Detection Banner
              if (_checkingDuplicate)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: LinearProgressIndicator(minHeight: 3),
                )
              else if (dup != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: EscomTheme.outageAlertRed,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: EscomTheme.outageAlertRed,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Reporte Duplicado Detectado • Folio ${dup.folio}',
                              style: const TextStyle(
                                color: EscomTheme.outageAlertRed,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'El elemento $_resolvedEquipmentCode en $_selectedLaboratory ya cuenta con un reporte activo (${dup.status.label}: "${dup.title}"). No es necesario levantar otro ticket hasta que sea cerrado.',
                              style: const TextStyle(
                                color: Color(0xFF7F1D1D),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: EscomTheme.successGreen.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 17,
                        color: EscomTheme.successGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sin reportes activos duplicados para $_resolvedEquipmentCode en $_selectedLaboratory.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: EscomTheme.successGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 14),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Título Breve de la Falla ($_resolvedEquipmentCode)',
                  hintText: 'Ej. No enciende / Sin señal de video / No enfría',
                  prefixIcon: const Icon(Icons.title_rounded),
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
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Descripción del Problema (Obligatoria)',
                  hintText:
                      'Describe la falla detectada para que el personal de la UDI la resuelva...',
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

              _buildPhotoPickerSection(
                'Fotografía de Evidencia (* Obligatoria para levantar ticket)',
              ),
            ],
          ),
        ),
      ),
    );
  }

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
                        'Reposición o recuperación de cuenta @alumno.ipn.mx.',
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
            _InfoRow(
              label: 'Solicitante:',
              value: widget.currentUser.fullName,
            ),
            _InfoRow(
              label: 'Boleta / ID:',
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
            _buildPhotoPickerSection(
              'Fotografía de Credencial / Evidencia (* Obligatoria para levantar ticket)',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoPickerSection(String heading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          heading,
          style: const TextStyle(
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
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.image_outlined,
                      size: 36,
                      color: EscomTheme.escomCyan,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Fotografía adjuntada correctamente.',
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
      ],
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
          color: isSelected
              ? activeColor.withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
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
                color: isSelected ? activeColor : null,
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
            width: 135,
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
