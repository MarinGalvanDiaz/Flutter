import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Dedicated menu for dichotomous Laboratory Occupancy per ESCOM Hour (`1.5h` blocks).
///
/// - Stores ONLY dichotomous status (`Ocupado` / `Libre`), without class/group info.
/// - Provides two complementary modes:
///   1. **Registro por Laboratorio y Hora ESCOM**: Choose laboratory (`1104`..`4013`)
///      and toggle each ESCOM hour block dichotomously (`Ocupado` / `No Ocupado`).
///   2. **Tabla Diaria Completa (12 Labs × 9 Horas ESCOM)**: Allows the Jefe de la UDI
///      (and staff) to inspect any day's complete occupancy matrix in a single table.
class LabOccupancyMenuView extends StatefulWidget {
  /// Creates a [LabOccupancyMenuView].
  const LabOccupancyMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;

  @override
  State<LabOccupancyMenuView> createState() => _LabOccupancyMenuViewState();
}

class _LabOccupancyMenuViewState extends State<LabOccupancyMenuView> {
  String _selectedLabCode = EscomCatalog.laboratoryCodes.first;
  bool _showDailyTableMode = false;

  @override
  void initState() {
    super.initState();
    // Default Jefe de la UDI to the Daily Table view, and Worker to the Quick Register view
    _showDailyTableMode = widget.currentUser.role == UserRole.jefeUdi;
  }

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

  Future<void> _shiftDate(int deltaDays) async {
    final current =
        DateTime.tryParse(widget.ticketsViewModel.selectedOccupancyDate) ??
            DateTime.now();
    final next = current.add(Duration(days: deltaDays));
    await widget.ticketsViewModel
        .selectOccupancyDate(EscomCatalog.formatDate(next));
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.currentUser.role == UserRole.jefeUdi ||
        widget.currentUser.role == UserRole.trabajadorUdi;

    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final selectedDate = widget.ticketsViewModel.selectedOccupancyDate;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            // Date & Mode Selector Header Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Ocupación Dicotómica de Laboratorios (Hora ESCOM)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Registro dicotómico (Ocupado / Libre) cada Hora ESCOM (bloques de 1.5 hrs), sin datos de asignatura.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Day Selector Row
                    Row(
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Día anterior',
                          onPressed: () => _shiftDate(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 17,
                            ),
                            label: Text('Día: $selectedDate'),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Día siguiente',
                          onPressed: () => _shiftDate(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // View Switcher: Registro por Laboratorio vs Tabla por Día
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        ChoiceChip(
                          avatar: Icon(
                            Icons.table_chart_outlined,
                            size: 17,
                            color: _showDailyTableMode
                                ? Colors.white
                                : EscomTheme.escomBlue,
                          ),
                          label: const Text('Tabla de Ocupación por Día'),
                          selected: _showDailyTableMode,
                          selectedColor: EscomTheme.escomBlue,
                          labelStyle: TextStyle(
                            color: _showDailyTableMode ? Colors.white : null,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) {
                            setState(() => _showDailyTableMode = true);
                          },
                        ),
                        ChoiceChip(
                          avatar: Icon(
                            Icons.toggle_on_outlined,
                            size: 18,
                            color: !_showDailyTableMode
                                ? Colors.white
                                : EscomTheme.escomBlue,
                          ),
                          label: const Text('Registrar por Laboratorio'),
                          selected: !_showDailyTableMode,
                          selectedColor: EscomTheme.escomBlue,
                          labelStyle: TextStyle(
                            color: !_showDailyTableMode ? Colors.white : null,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) {
                            setState(() => _showDailyTableMode = false);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            if (_showDailyTableMode)
              _buildDailyMatrixTable(canEdit)
            else
              _buildSingleLabHourlyRegister(canEdit),
          ],
        );
      },
    );
  }

  Widget _buildSingleLabHourlyRegister(bool canEdit) {
    final labLabel =
        EscomCatalog.laboratories[_selectedLabCode] ?? _selectedLabCode;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DropdownButtonFormField<String>(
              key: ValueKey<String>(_selectedLabCode),
              initialValue: _selectedLabCode,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Escoge el Laboratorio ESCOM',
                prefixIcon: Icon(Icons.meeting_room_outlined),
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
            const SizedBox(height: 14),
            Text(
              'Bloques de Hora ESCOM • $labLabel',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 8),
            ...EscomCatalog.escomHourSlots.map((slot) {
              final occupied = widget.ticketsViewModel
                  .isLabSlotOccupied(_selectedLabCode, slot);
              final statusColor = occupied
                  ? EscomTheme.outageAlertRed
                  : EscomTheme.successGreen;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.32),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      occupied
                          ? Icons.cancel_presentation_rounded
                          : Icons.check_circle_outline_rounded,
                      color: statusColor,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Hora ESCOM: $slot',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            occupied ? 'OCUPADO' : 'NO OCUPADO (LIBRE)',
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: occupied,
                      activeThumbColor: EscomTheme.outageAlertRed,
                      onChanged: canEdit
                          ? (val) {
                              widget.ticketsViewModel
                                  .setLaboratorySlotOccupancy(
                                labCode: _selectedLabCode,
                                hourSlot: slot,
                                isOccupied: val,
                                updatedByName: widget.currentUser.fullName,
                              );
                            }
                          : null,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyMatrixTable(bool canEdit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.grid_on_rounded,
                  size: 19,
                  color: EscomTheme.escomBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tabla Diaria (${widget.ticketsViewModel.selectedOccupancyDate}) • 12 Laboratorios × 9 Horas ESCOM',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            if (canEdit)
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  'Toca cualquier celda para alternar dicotómicamente entre Ocupado y Libre:',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 44,
                dataRowMinHeight: 44,
                dataRowMaxHeight: 52,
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
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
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
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      ...EscomCatalog.escomHourSlots.map((slot) {
                        final occupied = widget.ticketsViewModel
                            .isLabSlotOccupied(labEntry.key, slot);
                        final bg = occupied
                            ? EscomTheme.outageAlertRed.withValues(alpha: 0.14)
                            : EscomTheme.successGreen.withValues(alpha: 0.12);
                        final fg = occupied
                            ? EscomTheme.outageAlertRed
                            : EscomTheme.successGreen;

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
                                      updatedByName:
                                          widget.currentUser.fullName,
                                    );
                                  }
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: fg.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                occupied ? 'Ocupado' : 'Libre',
                                style: TextStyle(
                                  color: fg,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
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
      ),
    );
  }
}
