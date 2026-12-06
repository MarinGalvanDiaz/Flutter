import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Dedicated menu for Social Service Hours:
/// - For **Jefe de la UDI**: Selects/changes which single UDI worker registers
///   hours, searches students by name, inspects all students in a `DataTable`,
///   and clicks any student to register (entry/exit), edit, or delete hours.
/// - For **Designated Trabajador UDI**: Views the `DataTable` of all social
///   service students and clicks any student to register, edit, or delete hours.
/// - For **Alumno de Servicio Social**: Views their own progress toward 480h
///   and their complete table of entry/exit shifts.
class SocialServiceHoursMenuView extends StatefulWidget {
  /// Creates a [SocialServiceHoursMenuView].
  const SocialServiceHoursMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;

  @override
  State<SocialServiceHoursMenuView> createState() =>
      _SocialServiceHoursMenuViewState();
}

class _SocialServiceHoursMenuViewState
    extends State<SocialServiceHoursMenuView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.ticketsViewModel.studentNameSearchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStudentDetail(UserModel student) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentHoursDetailScreen(
          student: student,
          actor: widget.currentUser,
          ticketsViewModel: widget.ticketsViewModel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        if (widget.currentUser.role == UserRole.servicioSocial) {
          return _buildOwnStudentHoursView();
        }

        final canManage = widget.ticketsViewModel
            .canUserManageSocialServiceHours(widget.currentUser);
        final designatedName =
            widget.ticketsViewModel.systemAlert.designatedHoursWorkerName ??
                'Sin asignar';

        if (!canManage) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.lock_person_outlined,
                        size: 46,
                        color: EscomTheme.ipnGuinda,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Acceso Restringido al Registro de Horas',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Por disposición de la UDI, únicamente el Jefe de la UDI y el trabajador designado ($designatedName) pueden consultar y registrar las horas de los alumnos de Servicio Social.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final summaries = widget.ticketsViewModel.socialServiceSummary;
        final workers = widget.ticketsViewModel.workers;
        final currentDesignatedId =
            widget.ticketsViewModel.systemAlert.designatedHoursWorkerId;

        UserModel? selectedWorker;
        for (final w in workers) {
          if (w.id == currentDesignatedId) {
            selectedWorker = w;
            break;
          }
        }
        selectedWorker ??= workers.isNotEmpty ? workers.first : null;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            // 1. Jefe UDI Selector: Choose who registers Social Service hours
            if (widget.currentUser.role == UserRole.jefeUdi &&
                workers.isNotEmpty)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Row(
                        children: <Widget>[
                          Icon(
                            Icons.verified_user_outlined,
                            color: EscomTheme.ipnGuinda,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Trabajador Designado para Registrar Horas',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Solo tú (Jefe UDI) y el trabajador de la UDI seleccionado aquí pueden ver la tabla global y registrar, editar o eliminar horas:',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String?>(selectedWorker?.id),
                        initialValue: selectedWorker?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Trabajador UDI Autorizado',
                          prefixIcon: Icon(Icons.engineering_outlined),
                        ),
                        items: workers
                            .map(
                              (w) => DropdownMenuItem<String>(
                                value: w.id,
                                child: Text(
                                  '${w.fullName} (${w.email})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (workerId) {
                          if (workerId == null) return;
                          final chosen =
                              workers.firstWhere((w) => w.id == workerId);
                          widget.ticketsViewModel.setDesignatedHoursWorker(
                            worker: chosen,
                            jefeUser: widget.currentUser,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              )
            else
              const Card(
                margin: EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                    Icons.verified_rounded,
                    color: EscomTheme.successGreen,
                  ),
                  title: Text(
                    'Eres el Trabajador Designado por el Jefe de la UDI',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    'Selecciona a cualquier alumno en la tabla para registrar entrada/salida, editar o eliminar sus horas.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),

            // 2. Search by Student Name + DataTable of All Social Service Students
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Tabla General de Alumnos de Servicio Social',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Haz clic sobre un alumno en la tabla para registrar sus horas (fecha y hora de entrada/salida), editarlas o eliminarlas.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged:
                          widget.ticketsViewModel.setStudentNameSearchQuery,
                      decoration: InputDecoration(
                        hintText:
                            'Buscar alumno de servicio social por nombre...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  widget.ticketsViewModel
                                      .setStudentNameSearchQuery('');
                                },
                                icon: const Icon(Icons.clear_rounded),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (summaries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No se encontraron alumnos de servicio social.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          showCheckboxColumn: false,
                          headingRowHeight: 44,
                          columns: const <DataColumn>[
                            DataColumn(
                              label: Text(
                                'Alumno (Click para gestionar)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Boleta',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            DataColumn(
                              numeric: true,
                              label: Text(
                                'Acumuladas',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            DataColumn(
                              numeric: true,
                              label: Text(
                                'Restantes (480h)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Estado',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                          rows: summaries.map((row) {
                            final studentModel = UserModel(
                              id: row.studentId,
                              identifier: row.identifier,
                              fullName: row.fullName,
                              email: row.email,
                              role: UserRole.servicioSocial,
                            );

                            return DataRow(
                              onSelectChanged: (_) =>
                                  _openStudentDetail(studentModel),
                              cells: <DataCell>[
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 15,
                                        color: EscomTheme.escomBlue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        row.fullName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: EscomTheme.escomBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                DataCell(Text(row.identifier)),
                                DataCell(
                                  Text(
                                    '${row.totalHours.toStringAsFixed(2)} h',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    '${row.remainingHours.toStringAsFixed(2)} h',
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (row.isCompleted
                                              ? EscomTheme.successGreen
                                              : EscomTheme.escomCyan)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      row.isCompleted
                                          ? 'Concluido (480h)'
                                          : 'En curso (${row.recordsCount} reg.)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
                                        color: row.isCompleted
                                            ? EscomTheme.successGreen
                                            : EscomTheme.escomCyan,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOwnStudentHoursView() {
    final hours = widget.ticketsViewModel.socialServiceHours;
    final total = widget.ticketsViewModel.totalSocialServiceHours;
    final remaining = (EscomCatalog.targetSocialServiceHours - total)
        .clamp(0.0, EscomCatalog.targetSocialServiceHours);
    final progress =
        (total / EscomCatalog.targetSocialServiceHours).clamp(0.0, 1.0);
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('HH:mm');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Text(
                      'Avance de Servicio Social (Meta 480 hrs)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      '${total.toStringAsFixed(2)} / 480 hrs',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0D9488),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: const Color(0xFFE2E8F0),
                    color: const Color(0xFF0D9488),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  remaining <= 0
                      ? '¡Felicidades! Has completado tus 480 horas. Se envió notificación por correo a ti y al Jefe de la UDI.'
                      : 'Horas restantes por cubrir: ${remaining.toStringAsFixed(2)} hrs.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Mis Registros de Entrada y Salida',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 10),
                if (hours.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Aún no tienes asistencias registradas.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const <DataColumn>[
                        DataColumn(label: Text('Fecha')),
                        DataColumn(label: Text('Entrada')),
                        DataColumn(label: Text('Salida')),
                        DataColumn(numeric: true, label: Text('Horas')),
                        DataColumn(label: Text('Registrado por')),
                      ],
                      rows: hours.map((h) {
                        return DataRow(
                          cells: <DataCell>[
                            DataCell(Text(dateFmt.format(h.checkIn))),
                            DataCell(Text(timeFmt.format(h.checkIn))),
                            DataCell(Text(timeFmt.format(h.checkOut))),
                            DataCell(
                              Text(
                                '${h.hours.toStringAsFixed(2)} h',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            DataCell(Text(h.recordedByName)),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Detail screen opened when clicking a Social Service student in the table.
/// Allows registering new hours (Date + Entry Time + Exit Time -> auto-calculated),
/// editing existing entries, and deleting entries.
class StudentHoursDetailScreen extends StatelessWidget {
  /// Creates a [StudentHoursDetailScreen].
  const StudentHoursDetailScreen({
    super.key,
    required this.student,
    required this.actor,
    required this.ticketsViewModel,
  });

  final UserModel student;
  final UserModel actor;
  final TicketsViewModel ticketsViewModel;

  Future<void> _showAddOrEditDialog(
    BuildContext context, {
    SocialServiceHourModel? existing,
  }) async {
    final initialCheckIn = existing?.checkIn ??
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          9,
          0,
        );
    final initialCheckOut = existing?.checkOut ??
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          13,
          0,
        );

    DateTime selectedDate = DateTime(
      initialCheckIn.year,
      initialCheckIn.month,
      initialCheckIn.day,
    );
    TimeOfDay entryTime = TimeOfDay.fromDateTime(initialCheckIn);
    TimeOfDay exitTime = TimeOfDay.fromDateTime(initialCheckOut);
    final notesCtrl =
        TextEditingController(text: existing?.activityDescription ?? '');

    DateTime compose(DateTime d, TimeOfDay t) =>
        DateTime(d.year, d.month, d.day, t.hour, t.minute);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final checkInDt = compose(selectedDate, entryTime);
            final checkOutDt = compose(selectedDate, exitTime);
            final computedHours =
                SocialServiceHourModel.calculateHours(checkInDt, checkOutDt);
            final isValidRange = computedHours > 0 && computedHours <= 24;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      existing == null
                          ? 'Registrar Horas • ${student.fullName}'
                          : 'Editar Registro de Horas',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Selecciona la fecha, hora de entrada y hora de salida. Las horas acreditadas se calculan automáticamente.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),

                    // Date Picker
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setSheetState(() => selectedDate = picked);
                        }
                      },
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        'Fecha: ${EscomCatalog.formatDate(selectedDate)}',
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Entry & Exit Time Pickers
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: entryTime,
                              );
                              if (t != null) {
                                setSheetState(() => entryTime = t);
                              }
                            },
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: Text('Entrada: ${entryTime.format(ctx)}'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: exitTime,
                              );
                              if (t != null) {
                                setSheetState(() => exitTime = t);
                              }
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: Text('Salida: ${exitTime.format(ctx)}'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Calculated Hours Preview Box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (isValidRange
                                ? EscomTheme.successGreen
                                : EscomTheme.outageAlertRed)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            isValidRange
                                ? Icons.calculate_outlined
                                : Icons.error_outline_rounded,
                            color: isValidRange
                                ? EscomTheme.successGreen
                                : EscomTheme.outageAlertRed,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isValidRange
                                  ? 'Horas Calculadas Automáticamente: ${computedHours.toStringAsFixed(2)} hrs'
                                  : 'La hora de salida debe ser posterior a la hora de entrada.',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isValidRange
                                    ? EscomTheme.successGreen
                                    : EscomTheme.outageAlertRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Observaciones / Actividad (Opcional)',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: !isValidRange
                          ? null
                          : () async {
                              bool ok;
                              if (existing == null) {
                                ok = await ticketsViewModel
                                    .recordHoursForSocialService(
                                  student: student,
                                  recorder: actor,
                                  checkIn: checkInDt,
                                  checkOut: checkOutDt,
                                  activityDescription: notesCtrl.text.trim(),
                                );
                              } else {
                                ok = await ticketsViewModel
                                    .updateSocialServiceHourEntry(
                                  recordId: existing.id,
                                  actor: actor,
                                  checkIn: checkInDt,
                                  checkOut: checkOutDt,
                                  activityDescription: notesCtrl.text.trim(),
                                );
                              }
                              if (ok && ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                            },
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        existing == null
                            ? 'Guardar Registro (${computedHours.toStringAsFixed(2)} hrs)'
                            : 'Actualizar Registro (${computedHours.toStringAsFixed(2)} hrs)',
                      ),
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

  Future<void> _confirmDelete(
    BuildContext context,
    SocialServiceHourModel entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Registro de Horas'),
        content: Text(
          '¿Deseas eliminar el registro de ${entry.hours.toStringAsFixed(2)} hrs de ${student.fullName}?',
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
      ),
    );

    if (confirmed == true) {
      await ticketsViewModel.deleteSocialServiceHourEntry(
        recordId: entry.id,
        actor: actor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: Text('Horas • ${student.fullName}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: EscomTheme.escomBlue,
        foregroundColor: Colors.white,
        onPressed: () => _showAddOrEditDialog(context),
        icon: const Icon(Icons.more_time_rounded),
        label: const Text('Registrar Entrada / Salida'),
      ),
      body: ListenableBuilder(
        listenable: ticketsViewModel,
        builder: (context, _) {
          final records = ticketsViewModel.hoursForStudent(student.id);
          final total =
              records.fold<double>(0.0, (acc, item) => acc + item.hours);
          final progress =
              (total / EscomCatalog.targetSocialServiceHours).clamp(0.0, 1.0);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        student.fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        'Boleta: ${student.identifier} • ${student.email}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'Total Acumulado: ${total.toStringAsFixed(2)} / 480.00 hrs',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                          if (total >= EscomCatalog.targetSocialServiceHours)
                            const Chip(
                              label: Text('480h Completadas (Correo Enviado)'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 9,
                          backgroundColor: const Color(0xFFE2E8F0),
                          color: const Color(0xFF0D9488),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (records.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Este alumno aún no tiene registros de horas. Presiona "Registrar Entrada / Salida" para añadir el primero.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...records.map((entry) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            const Color(0xFF0D9488).withValues(alpha: 0.14),
                        child: Text(
                          '${entry.hours.toStringAsFixed(1)}h',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0D9488),
                          ),
                        ),
                      ),
                      title: Text(
                        '${dateFmt.format(entry.checkIn)} • ${timeFmt.format(entry.checkIn)} a ${timeFmt.format(entry.checkOut)} (${entry.hours.toStringAsFixed(2)} hrs)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        '${entry.activityDescription.isNotEmpty ? "${entry.activityDescription}\n" : ""}Registrado por: ${entry.recordedByName}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: 'Editar entrada / salida',
                            onPressed: () =>
                                _showAddOrEditDialog(context, existing: entry),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: EscomTheme.escomBlue,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Eliminar registro',
                            onPressed: () => _confirmDelete(context, entry),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: EscomTheme.outageAlertRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
