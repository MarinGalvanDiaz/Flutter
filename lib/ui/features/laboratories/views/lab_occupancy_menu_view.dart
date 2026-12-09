import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

// Modos de filtrado rápido para listar laboratorios en el bloque horario activo.
enum _LabFilterMode { todos, libres, ocupados }

/// Pantalla de ocupación de laboratorios en Pocket UDI (Frame `14 · Laboratorios`).
/// Conserva el registro dicotómico (Libre / Ocupado) por bloques de Hora ESCOM (`1.5h`)
/// y la tabla diaria matricial de 12 laboratorios × 9 bloques horarios.
class LabOccupancyMenuView extends StatefulWidget {
  /// Crea una instancia de [LabOccupancyMenuView].
  const LabOccupancyMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    this.onBack,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final VoidCallback? onBack;

  @override
  State<LabOccupancyMenuView> createState() => _LabOccupancyMenuViewState();
}

class _LabOccupancyMenuViewState extends State<LabOccupancyMenuView> {
  String _selectedLabCode = EscomCatalog.laboratoryCodes.first;
  String _selectedHourSlot = EscomCatalog.escomHourSlots.first;
  _LabFilterMode _filterMode = _LabFilterMode.todos;
  bool _showDailyTableMode = false;

  // Abre el selector de fecha para consultar o registrar la ocupación de otro día.
  Future<void> _pickDate() async {
    final current =
        DateTime.tryParse(widget.ticketsViewModel.selectedOccupancyDate) ??
            DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      await widget.ticketsViewModel
          .selectOccupancyDate(EscomCatalog.formatDate(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Solo jefatura y trabajadores de la UDI tienen permiso para modificar la ocupación.
    final canEdit = widget.currentUser.role == UserRole.jefeUdi ||
        widget.currentUser.role == UserRole.trabajadorUdi;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final selectedDate = widget.ticketsViewModel.selectedOccupancyDate;
        final labEntries = EscomCatalog.laboratories.entries.where((entry) {
          final occupied = widget.ticketsViewModel
              .isLabSlotOccupied(entry.key, _selectedHourSlot);
          switch (_filterMode) {
            case _LabFilterMode.todos:
              return true;
            case _LabFilterMode.libres:
              return !occupied;
            case _LabFilterMode.ocupados:
              return occupied;
          }
        }).toList();

        final selectedLabOccupied = widget.ticketsViewModel
            .isLabSlotOccupied(_selectedLabCode, _selectedHourSlot);
        final selectedLabName =
            EscomCatalog.laboratories[_selectedLabCode] ?? _selectedLabCode;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          children: <Widget>[
            PocketScreenHeader(
              title: 'Laboratorios',
              subtitle: 'Registra la disponibilidad de los espacios.',
              onBack: widget.onBack,
              trailing: InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: EscomTheme.softBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: EscomTheme.escomBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        selectedDate,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: EscomTheme.escomBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Píldoras de filtrado del Frame 14 · Laboratorios y selector de vista matricial diaria.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  PocketFilterPill(
                    label: 'Todos',
                    selected: !_showDailyTableMode &&
                        _filterMode == _LabFilterMode.todos,
                    unselectedSoftBlue: true,
                    onTap: () => setState(() {
                      _showDailyTableMode = false;
                      _filterMode = _LabFilterMode.todos;
                    }),
                  ),
                  const SizedBox(width: 10),
                  PocketFilterPill(
                    label: 'Libres',
                    selected: !_showDailyTableMode &&
                        _filterMode == _LabFilterMode.libres,
                    unselectedSoftBlue: true,
                    onTap: () => setState(() {
                      _showDailyTableMode = false;
                      _filterMode = _LabFilterMode.libres;
                    }),
                  ),
                  const SizedBox(width: 10),
                  PocketFilterPill(
                    label: 'Ocupados',
                    selected: !_showDailyTableMode &&
                        _filterMode == _LabFilterMode.ocupados,
                    unselectedSoftBlue: true,
                    onTap: () => setState(() {
                      _showDailyTableMode = false;
                      _filterMode = _LabFilterMode.ocupados;
                    }),
                  ),
                  const SizedBox(width: 10),
                  PocketFilterPill(
                    label: 'Tabla diaria (12×9)',
                    selected: _showDailyTableMode,
                    unselectedSoftBlue: true,
                    onTap: () => setState(() {
                      _showDailyTableMode = !_showDailyTableMode;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_showDailyTableMode)
              _buildDailyMatrixTable(canEdit, isDark)
            else ...<Widget>[
              // Barra horizontal de selección rápida para el bloque de Hora ESCOM.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: EscomCatalog.escomHourSlots.map((slot) {
                    final active = slot == _selectedHourSlot;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PocketFilterPill(
                        label: slot,
                        selected: active,
                        onTap: () => setState(() => _selectedHourSlot = slot),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // Tarjeta de registro rápido de ocupación correspondiente al Frame 14 · Laboratorios.
              if (canEdit) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF111C44) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Registrar ocupación',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : EscomTheme.escomBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Laboratorio',
                        style: TextStyle(
                          fontSize: 15,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>(_selectedLabCode),
                        initialValue: _selectedLabCode,
                        isExpanded: true,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF070F2B)
                              : EscomTheme.canvasGray,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: EscomCatalog.laboratories.entries
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.key,
                                child: Text(
                                  e.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedLabCode = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bloque Hora ESCOM: $_selectedHourSlot ($selectedDate)',
                        style: TextStyle(
                          fontSize: 15.5,
                          color: isDark ? Colors.white : EscomTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        selectedLabOccupied
                            ? 'Estado actual en este bloque: Ocupado'
                            : 'Estado actual en este bloque: Libre para la comunidad',
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () {
                    widget.ticketsViewModel.setLaboratorySlotOccupancy(
                      labCode: _selectedLabCode,
                      hourSlot: _selectedHourSlot,
                      isOccupied: !selectedLabOccupied,
                      updatedByName: widget.currentUser.fullName,
                    );
                  },
                  child: Text(
                    selectedLabOccupied
                        ? 'Marcar $selectedLabName como libre'
                        : 'Marcar como ocupado',
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Tarjetas individuales de laboratorio (Frame 14); si el usuario puede editar, tocar alterna el estado.
              ...labEntries.map((entry) {
                final occupied = widget.ticketsViewModel
                    .isLabSlotOccupied(entry.key, _selectedHourSlot);
                final isChosen = entry.key == _selectedLabCode;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: isDark ? const Color(0xFF111C44) : Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () {
                        setState(() => _selectedLabCode = entry.key);
                        if (canEdit) {
                          widget.ticketsViewModel.setLaboratorySlotOccupancy(
                            labCode: entry.key,
                            hourSlot: _selectedHourSlot,
                            isOccupied: !occupied,
                            updatedByName: widget.currentUser.fullName,
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          border: isChosen
                              ? Border.all(
                                  color: EscomTheme.escomCyan,
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: Row(
                          children: <Widget>[
                            PocketPngIcon(
                              assetPath: 'assets/icons/lab_navy.png',
                              fallbackIcon: Icons.desktop_windows_outlined,
                              size: 24,
                              color: isDark ? Colors.white : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.value,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : EscomTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    occupied
                                        ? 'Ocupado · bloque $_selectedHourSlot'
                                        : 'Disponible para la comunidad · $_selectedHourSlot',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: EscomTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            PocketPillBadge(
                              label: occupied ? 'Ocupado' : 'Libre',
                              backgroundColor: occupied
                                  ? EscomTheme.warningBg
                                  : EscomTheme.successBg,
                              textColor: occupied
                                  ? EscomTheme.warningAmber
                                  : EscomTheme.successGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }

  /// Construye la tabla matricial diaria (12 laboratorios × 9 bloques de Hora ESCOM) con edición directa por celda.
  Widget _buildDailyMatrixTable(bool canEdit, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111C44) : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Tabla diaria (${widget.ticketsViewModel.selectedOccupancyDate})',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: isDark ? Colors.white : EscomTheme.escomBlue,
            ),
          ),
          if (canEdit)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 10),
              child: Text(
                'Toca cualquier bloque para alternar entre Libre y Ocupado:',
                style: TextStyle(
                  fontSize: 13,
                  color: EscomTheme.textSecondary,
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 42,
              dataRowMinHeight: 44,
              dataRowMaxHeight: 50,
              columnSpacing: 14,
              columns: <DataColumn>[
                const DataColumn(
                  label: Text(
                    'Laboratorio',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                ...EscomCatalog.escomHourSlots.map(
                  (slot) => DataColumn(
                    label: Text(
                      slot,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
              rows: EscomCatalog.laboratories.entries.map((labEntry) {
                return DataRow(
                  cells: <DataCell>[
                    DataCell(
                      SizedBox(
                        width: 175,
                        child: Text(
                          labEntry.value,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                    ...EscomCatalog.escomHourSlots.map((slot) {
                      final occupied = widget.ticketsViewModel
                          .isLabSlotOccupied(labEntry.key, slot);
                      return DataCell(
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: canEdit
                              ? () {
                                  widget.ticketsViewModel
                                      .setLaboratorySlotOccupancy(
                                    labCode: labEntry.key,
                                    hourSlot: slot,
                                    isOccupied: !occupied,
                                    updatedByName: widget.currentUser.fullName,
                                  );
                                }
                              : null,
                          child: PocketPillBadge(
                            label: occupied ? 'Ocupado' : 'Libre',
                            backgroundColor: occupied
                                ? EscomTheme.warningBg
                                : EscomTheme.successBg,
                            textColor: occupied
                                ? EscomTheme.warningAmber
                                : EscomTheme.successGreen,
                          ),
                        ),
                      );
                    }),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
