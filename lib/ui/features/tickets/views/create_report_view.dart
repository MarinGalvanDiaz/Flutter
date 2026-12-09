import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Tipos de equipo o recurso reportables dentro de cada uno de los 12 laboratorios de la ESCOM.
enum LabTargetKind {
  pc('PC', 'PC (1 - 37)', Icons.computer_rounded),
  proyector('Proyector', 'Proyector', Icons.videocam_outlined),
  aireAcondicionado('A/C', 'Aire A/C', Icons.ac_unit_rounded);

  const LabTargetKind(this.codePrefix, this.label, this.icon);

  final String codePrefix;
  final String label;
  final IconData icon;
}

/// Pantalla de creación de reportes en Pocket UDI (Frame `05 · Crear ticket`).
/// Conserva la selección de los 12 laboratorios de ESCOM, 37 PCs / Proyector / A/C,
/// detección en tiempo real de reportes duplicados activos, respaldo offline en SQLite
/// y captura obligatoria de evidencia fotográfica.
class CreateReportView extends StatefulWidget {
  /// Crea una instancia de [CreateReportView].
  const CreateReportView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
    this.initialType = TicketType.malFuncionamiento,
    this.embeddedInMenu = false,
    this.onReportCreated,
    this.onBack,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;
  final TicketType initialType;
  final bool embeddedInMenu;
  final VoidCallback? onReportCreated;
  final VoidCallback? onBack;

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

  // Resuelve el código estandarizado del equipo seleccionado (PC-XX, Proyector o A/C).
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

  // Verifica si ya existe un reporte activo para el laboratorio y equipo seleccionados;
  // descarta resultados obsoletos si el usuario cambió de selección durante la consulta.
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

  // Obtiene la fotografía obligatoria del problema desde cámara o galería.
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

  // Valida campos, confirma ausencia de duplicado activo y exige foto antes de enviar o guardar en SQLite.
  Future<void> _submitReport() async {
    if (_selectedType == TicketType.malFuncionamiento) {
      if (!_formKey.currentState!.validate()) return;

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
            'La foto es necesaria para enviar tu reporte.';
      });
      return;
    }

    final equip = _resolvedEquipmentCode;
    final title = _selectedType == TicketType.perdidaCorreo
        ? 'Sin acceso a correo institucional'
        : (_titleController.text.trim().isNotEmpty
            ? _titleController.text.trim()
            : 'Falla en $equip ($_selectedLaboratory)');

    final description = _selectedType == TicketType.perdidaCorreo
        ? 'Solicitud de recuperación de correo institucional para ${widget.currentUser.fullName} (Boleta: ${widget.currentUser.identifier}).'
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

  // Etiqueta superior uniforme para cada campo del formulario.
  Widget _fieldLabel(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : EscomTheme.textPrimary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = widget.ticketsViewModel.isOnline;
    final hasBlockingDuplicate =
        _selectedType == TicketType.malFuncionamiento &&
            _duplicateActiveTicket != null;

    final effectiveBack = widget.onBack ??
        (!widget.embeddedInMenu ? () => Navigator.of(context).pop() : null);

    final bodyContent = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PocketScreenHeader(
                  title: 'Crear ticket',
                  subtitle: 'Cuéntanos qué necesitas resolver.',
                  onBack: effectiveBack,
                ),

                // Fila con insignia de estado (en línea o SQLite offline) y mascota UDI (Frame 05 · Crear ticket).
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: PocketPillBadge(
                          label: isOnline
                              ? '1 de 1 · Nuevo reporte'
                              : 'Modo SQLite sin internet',
                          backgroundColor: isOnline
                              ? EscomTheme.softBlue
                              : EscomTheme.warningBg,
                          textColor: isOnline
                              ? EscomTheme.escomBlue
                              : EscomTheme.warningAmber,
                        ),
                      ),
                    ),
                    const PocketMascotImage(width: 68, height: 82),
                  ],
                ),
                const SizedBox(height: 12),

                InternetOutageBanner(
                  alert: widget.ticketsViewModel.systemAlert,
                ),

                // 1. Selector de tipo de problema (equipo de laboratorio o cuenta institucional).
                _fieldLabel('Tipo de problema'),
                DropdownButtonFormField<TicketType>(
                  key: ValueKey<TicketType>(_selectedType),
                  initialValue: _selectedType,
                  isExpanded: true,
                  items: const <DropdownMenuItem<TicketType>>[
                    DropdownMenuItem<TicketType>(
                      value: TicketType.malFuncionamiento,
                      child: Text('Equipo de laboratorio'),
                    ),
                    DropdownMenuItem<TicketType>(
                      value: TicketType.perdidaCorreo,
                      child: Text('Cuenta institucional (@alumno.ipn.mx)'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _selectedType = val;
                      if (val == TicketType.perdidaCorreo) {
                        _duplicateActiveTicket = null;
                      }
                    });
                    _checkDuplicateSelection();
                  },
                ),
                const SizedBox(height: 16),

                if (_selectedType == TicketType.malFuncionamiento)
                  _buildLabEquipmentFields()
                else
                  _buildInstitutionalEmailSummary(),

                const SizedBox(height: 18),

                // Caja punteada para adjuntar fotografía obligatoria (Frame 05 · Crear ticket).
                PocketDashedPhotoBox(
                  title: 'Añadir foto obligatoria',
                  subtitle: 'Cámara o galería · JPG, PNG',
                  hasError: _photoValidationError != null,
                  onTapCamera: () => _pickPhoto(true),
                  onTapGallery: () => _pickPhoto(false),
                ),

                if (_problemPhotoBase64 != null) ...<Widget>[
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
                            base64Decode(_problemPhotoBase64!),
                            width: 46,
                            height: 46,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const PocketPngIcon(
                              assetPath: 'assets/icons/file.png',
                              fallbackIcon: Icons.image_outlined,
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'evidencia-reporte.jpg',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: EscomTheme.textPrimary,
                                ),
                              ),
                              Text(
                                'Foto adjunta lista para envío',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: EscomTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() => _problemPhotoBase64 = null);
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: EscomTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                Text(
                  _photoValidationError ??
                      'La foto es necesaria para enviar tu reporte.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: _photoValidationError != null
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: _photoValidationError != null
                        ? EscomTheme.outageAlertRed
                        : EscomTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),

                ListenableBuilder(
                  listenable: widget.ticketsViewModel,
                  builder: (context, _) {
                    return ElevatedButton(
                      onPressed: (widget.ticketsViewModel.isLoading ||
                              hasBlockingDuplicate ||
                              _checkingDuplicate)
                          ? null
                          : _submitReport,
                      child: Text(
                        hasBlockingDuplicate
                            ? 'Equipo ya cuenta con reporte activo'
                            : (isOnline
                                ? 'Enviar ticket'
                                : 'Guardar ticket en SQLite'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.embeddedInMenu) {
      return bodyContent;
    }

    return Scaffold(
      body: SafeArea(child: bodyContent),
    );
  }

  // Construye los selectores de laboratorio, tipo de equipo, alerta de duplicado, título y descripción.
  Widget _buildLabEquipmentFields() {
    final dup = _duplicateActiveTicket;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _fieldLabel('Ubicación / equipo'),
        DropdownButtonFormField<String>(
          key: ValueKey<String>(_selectedLaboratory),
          initialValue: _selectedLaboratory,
          isExpanded: true,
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
        const SizedBox(height: 10),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: LabTargetKind.values.map((kind) {
            final selected = _selectedTargetKind == kind;
            return PocketFilterPill(
              label: kind.label,
              selected: selected,
              unselectedSoftBlue: true,
              onTap: () {
                setState(() => _selectedTargetKind = kind);
                _checkDuplicateSelection();
              },
            );
          }).toList(),
        ),

        if (_selectedTargetKind == LabTargetKind.pc) ...<Widget>[
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            key: ValueKey<int>(_selectedPcNumber),
            initialValue: _selectedPcNumber,
            isExpanded: true,
            items: List<DropdownMenuItem<int>>.generate(
              EscomCatalog.pcsPerLaboratory,
              (index) {
                final num = index + 1;
                final code = EscomCatalog.pcCode(num);
                return DropdownMenuItem<int>(
                  value: num,
                  child: Text('Equipo $num ($code)'),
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

        const SizedBox(height: 10),
        if (_checkingDuplicate)
          const LinearProgressIndicator(minHeight: 3)
        else if (dup != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EscomTheme.highPriorityBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Reporte activo existente · #${dup.folio}',
                  style: const TextStyle(
                    color: EscomTheme.ipnGuinda,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_resolvedEquipmentCode en $_selectedLaboratory ya está reportado (${EscomTheme.shortStatusLabel(dup.status)}: "${dup.title}").',
                  style: const TextStyle(
                    color: EscomTheme.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 14),
        _fieldLabel('Título breve'),
        TextFormField(
          controller: _titleController,
          decoration: InputDecoration(
            hintText: 'Ej. La computadora no enciende ($_resolvedEquipmentCode)',
          ),
          validator: (val) {
            if (val == null || val.trim().length < 4) {
              return 'Ingresa un título breve (mínimo 4 caracteres).';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        _fieldLabel('Descripción'),
        TextFormField(
          controller: _descriptionController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe qué ocurre y desde cuándo…',
            alignLabelWithHint: true,
          ),
          validator: (val) {
            if (val == null || val.trim().length < 10) {
              return 'Describe el problema con al menos 10 caracteres.';
            }
            return null;
          },
        ),
      ],
    );
  }

  // Construye la tarjeta de resumen precargada para solicitudes de recuperación de correo institucional.
  Widget _buildInstitutionalEmailSummary() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Recuperación de cuenta institucional',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: EscomTheme.escomBlue,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Solicitante: ${widget.currentUser.fullName}',
            style: const TextStyle(
              fontSize: 15,
              color: EscomTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Boleta / ID: ${widget.currentUser.identifier} · ${widget.currentUser.email}',
            style: const TextStyle(
              fontSize: 14,
              color: EscomTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Adjunta una foto de tu credencial o comprobante institucional para procesar la reposición.',
            style: TextStyle(
              fontSize: 13.5,
              color: EscomTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
