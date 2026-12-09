import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Módulo de horas de servicio social en Pocket UDI:
/// - Frame `13 · Registrar horas` para Jefe de la UDI y Trabajador UDI designado
/// - Frame `16 · Mis horas` para alumnos de servicio social (`servicio_social`)
class SocialServiceHoursMenuView extends StatefulWidget {
  /// Crea una instancia de [SocialServiceHoursMenuView].
  const SocialServiceHoursMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    this.onBack,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final VoidCallback? onBack;

  @override
  State<SocialServiceHoursMenuView> createState() =>
      _SocialServiceHoursMenuViewState();
}

class _SocialServiceHoursMenuViewState
    extends State<SocialServiceHoursMenuView> {
  final TextEditingController _searchController = TextEditingController();
  String? _quickSelectedStudentId;
  DateTime _quickDate = DateTime.now();
  TimeOfDay _quickEntry = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _quickExit = const TimeOfDay(hour: 13, minute: 0);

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

  // Combina una fecha calendario con una hora del día en un único objeto DateTime.
  DateTime _compose(DateTime d, TimeOfDay t) =>
      DateTime(d.year, d.month, d.day, t.hour, t.minute);

  // Abre la pantalla de detalle del alumno para consultar, agregar, editar o eliminar jornadas individuales.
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

  // Formatea la cantidad de horas omitiendo decimales cuando corresponde a un entero exacto.
  String _formatHoursCompact(double h) {
    if ((h - h.roundToDouble()).abs() < 0.01) {
      return '${h.round()} h';
    }
    return '${h.toStringAsFixed(1)} h';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        // Si el usuario pertenece a servicio social, muestra únicamente su historial personal de horas.
        if (widget.currentUser.role == UserRole.servicioSocial) {
          return _buildOwnStudentHoursView(context);
        }

        final canManage = widget.ticketsViewModel
            .canUserManageSocialServiceHours(widget.currentUser);
        final designatedName =
            widget.ticketsViewModel.systemAlert.designatedHoursWorkerName ??
                'Sin asignar';

        // Restringe el registro de horas únicamente a la jefatura y al trabajador designado.
        if (!canManage) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
            children: <Widget>[
              PocketScreenHeader(
                title: 'Registrar horas',
                subtitle: 'Control de servicio social',
                onBack: widget.onBack,
              ),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: <Widget>[
                    const PocketMascotImage(width: 80, height: 96),
                    const SizedBox(height: 12),
                    const Text(
                      'Acceso exclusivo para personal autorizado',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: EscomTheme.escomBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Únicamente la jefatura UDI y el trabajador designado ($designatedName) pueden registrar o modificar horas de servicio social.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: EscomTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        return _buildManagerRegisterHoursView(context);
      },
    );
  }

  /// Construye la vista administrativa `13 · Registrar horas` con captura rápida,
  /// designación de trabajador responsable y directorio de alumnos.
  Widget _buildManagerRegisterHoursView(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ssStudents = widget.ticketsViewModel.socialServiceStudents;
    final summaries = widget.ticketsViewModel.socialServiceSummary;
    final workers = widget.ticketsViewModel.workers;
    final currentDesignatedId =
        widget.ticketsViewModel.systemAlert.designatedHoursWorkerId;

    UserModel? chosenStudent;
    if (ssStudents.isNotEmpty) {
      chosenStudent = ssStudents.firstWhere(
        (s) => s.id == _quickSelectedStudentId,
        orElse: () => ssStudents.first,
      );
    }

    UserModel? selectedWorker;
    for (final w in workers) {
      if (w.id == currentDesignatedId) {
        selectedWorker = w;
        break;
      }
    }
    selectedWorker ??= workers.isNotEmpty ? workers.first : null;

    final checkInDt = _compose(_quickDate, _quickEntry);
    final checkOutDt = _compose(_quickDate, _quickExit);
    final computedHours =
        SocialServiceHourModel.calculateHours(checkInDt, checkOutDt);
    final isValidShift = computedHours > 0 && computedHours <= 24;

    Widget fieldLabel(String text) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : EscomTheme.textPrimary,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      children: <Widget>[
        PocketScreenHeader(
          title: 'Registrar horas',
          subtitle: 'Control de servicio social',
          onBack: widget.onBack,
        ),

        Row(
          children: <Widget>[
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: PocketPillBadge(
                  label: widget.currentUser.role == UserRole.jefeUdi
                      ? 'Jefatura UDI · Control total'
                      : 'Registro por trabajador UDI',
                  backgroundColor: EscomTheme.softBlue,
                  textColor: EscomTheme.escomBlue,
                ),
              ),
            ),
            const PocketMascotImage(width: 68, height: 86),
          ],
        ),
        const SizedBox(height: 16),

        // Formulario rápido en línea correspondiente al Frame 13 · Registrar horas.
        if (ssStudents.isNotEmpty && chosenStudent != null) ...<Widget>[
          fieldLabel('Alumno de servicio social'),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(chosenStudent.id),
            initialValue: chosenStudent.id,
            isExpanded: true,
            items: ssStudents
                .map(
                  (s) => DropdownMenuItem<String>(
                    value: s.id,
                    child: Text(
                      '${s.fullName} · ${s.identifier}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _quickSelectedStudentId = val);
              }
            },
          ),
          const SizedBox(height: 16),

          fieldLabel('Fecha del servicio'),
          _TappableFieldBox(
            text: DateFormat('dd / MM / yyyy').format(_quickDate),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _quickDate,
                firstDate: DateTime(2024),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _quickDate = picked);
              }
            },
          ),
          const SizedBox(height: 16),

          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    fieldLabel('Hora de entrada'),
                    _TappableFieldBox(
                      text: _quickEntry.format(context),
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: _quickEntry,
                        );
                        if (t != null) {
                          setState(() => _quickEntry = t);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    fieldLabel('Hora de salida'),
                    _TappableFieldBox(
                      text: _quickExit.format(context),
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: _quickExit,
                        );
                        if (t != null) {
                          setState(() => _quickExit = t);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Tarjeta de resumen "Total de la jornada" (azul suave si es válida o alerta si la salida es anterior a la entrada).
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: isValidShift
                  ? EscomTheme.softBlue
                  : EscomTheme.highPriorityBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Total de la jornada',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isValidShift
                              ? EscomTheme.escomBlue
                              : EscomTheme.ipnGuinda,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isValidShift
                            ? 'Se sumará al registro del alumno.'
                            : 'La salida debe ser posterior a la entrada.',
                        style: TextStyle(
                          fontSize: 14,
                          color: isValidShift
                              ? EscomTheme.escomBlue
                              : EscomTheme.ipnGuinda,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  isValidShift ? _formatHoursCompact(computedHours) : '0 h',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: isValidShift
                        ? EscomTheme.escomBlue
                        : EscomTheme.ipnGuinda,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          ElevatedButton(
            onPressed: !isValidShift
                ? null
                : () async {
                    await widget.ticketsViewModel.recordHoursForSocialService(
                      student: chosenStudent!,
                      recorder: widget.currentUser,
                      checkIn: checkInDt,
                      checkOut: checkOutDt,
                      activityDescription: 'Jornada registrada en Pocket UDI',
                    );
                  },
            child: Text(
              isValidShift
                  ? 'Guardar ${_formatHoursCompact(computedHours).replaceAll("h", "horas")}'
                  : 'Horario inválido',
            ),
          ),
          const SizedBox(height: 26),
        ],

        // Selector exclusivo de la jefatura UDI para designar al trabajador responsable de registrar horas.
        if (widget.currentUser.role == UserRole.jefeUdi &&
            workers.isNotEmpty) ...<Widget>[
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
                  'Trabajador responsable de horas',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : EscomTheme.escomBlue,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Designa qué trabajador de la UDI puede registrar y editar asistencias:',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: EscomTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey<String?>(selectedWorker?.id),
                  initialValue: selectedWorker?.id,
                  isExpanded: true,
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
          const SizedBox(height: 20),
        ],

        // Directorio de alumnos de servicio social (al tocar un registro se abre su historial editable).
        Text(
          'Avance de alumnos (toca para editar)',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : EscomTheme.escomBlue,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF111C44) : Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: widget.ticketsViewModel.setStudentNameSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Buscar alumno por nombre o boleta',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              prefixIcon: Padding(
                padding: EdgeInsets.all(14),
                child: PocketPngIcon(
                  assetPath: 'assets/icons/search.png',
                  fallbackIcon: Icons.search_rounded,
                  size: 22,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...summaries.map((row) {
          final studentModel = UserModel(
            id: row.studentId,
            identifier: row.identifier,
            fullName: row.fullName,
            email: row.email,
            role: UserRole.servicioSocial,
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: isDark ? const Color(0xFF111C44) : Colors.white,
              borderRadius: BorderRadius.circular(15),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => _openStudentDetail(studentModel),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      PocketPngIcon(
                        assetPath: 'assets/icons/clock_navy.png',
                        fallbackIcon: Icons.access_time_rounded,
                        size: 24,
                        color: isDark ? Colors.white : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              row.fullName,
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
                              '${row.identifier} · Restan ${row.remainingHours.toStringAsFixed(1)} h',
                              style: const TextStyle(
                                fontSize: 14,
                                color: EscomTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PocketPillBadge(
                        label: '${row.totalHours.toStringAsFixed(1)} h',
                        backgroundColor: row.isCompleted
                            ? EscomTheme.successBg
                            : EscomTheme.softBlue,
                        textColor: row.isCompleted
                            ? EscomTheme.successGreen
                            : EscomTheme.escomBlue,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  /// Construye la vista `16 · Mis horas` para el alumno de servicio social con avance hacia 480 h y jornadas registradas.
  Widget _buildOwnStudentHoursView(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hours = widget.ticketsViewModel.socialServiceHours;
    final total = widget.ticketsViewModel.totalSocialServiceHours;
    final progress =
        (total / EscomCatalog.targetSocialServiceHours).clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final timeFmt = DateFormat('HH:mm');
    final dateFmt = DateFormat('dd/MM/yyyy');

    final now = DateTime.now();
    final weekCutoff = now.subtract(const Duration(days: 7));
    final weekRecords =
        hours.where((h) => h.checkIn.isAfter(weekCutoff)).toList();
    final weekTotal =
        weekRecords.fold<double>(0, (acc, item) => acc + item.hours);

    final totalDisplay = (total - total.roundToDouble()).abs() < 0.01
        ? '${total.round()}'
        : total.toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      children: <Widget>[
        PocketScreenHeader(
          title: 'Mis horas',
          subtitle: 'Tu avance de servicio social',
          onBack: widget.onBack,
        ),

        // Tarjeta de progreso en azul marino con mascota UDI correspondiente al Frame 16 · Mis horas.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: EscomTheme.escomBlue,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Horas acumuladas',
                      style: TextStyle(
                        color: EscomTheme.onNavyMuted,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$totalDisplay / 480 h',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: const Color(0xFF34436F),
                        color: const Color(0xFF74A6FF),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$pct% de tu servicio completado',
                      style: const TextStyle(
                        color: EscomTheme.onNavyMuted,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            const PocketMascotImage(width: 78, height: 98),
          ],
        ),
        const SizedBox(height: 24),

        Text(
          'Esta semana',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : EscomTheme.escomBlue,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF111C44) : Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: <Widget>[
              PocketPngIcon(
                assetPath: 'assets/icons/clock_navy.png',
                fallbackIcon: Icons.access_time_rounded,
                size: 24,
                color: isDark ? Colors.white : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${_formatHoursCompact(weekTotal).replaceAll("h", "horas")} registradas',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : EscomTheme.escomBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${weekRecords.length} jornada(s) · Validado por la UDI',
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
        ),
        const SizedBox(height: 24),

        Text(
          'Registro de jornadas',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : EscomTheme.escomBlue,
          ),
        ),
        const SizedBox(height: 12),

        if (hours.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111C44) : Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Text(
              'Aún no tienes jornadas registradas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: EscomTheme.textSecondary),
            ),
          )
        else
          ...hours.map((h) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF111C44) : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: <Widget>[
                    PocketPngIcon(
                      assetPath: 'assets/icons/clock_navy.png',
                      fallbackIcon: Icons.access_time_rounded,
                      size: 24,
                      color: isDark ? Colors.white : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            dateFmt.format(h.checkIn.toLocal()),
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
                            '${timeFmt.format(h.checkIn.toLocal())} – ${timeFmt.format(h.checkOut.toLocal())} · ${h.recordedByName}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: EscomTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PocketPillBadge(
                      label: _formatHoursCompact(h.hours),
                      backgroundColor: EscomTheme.softBlue,
                      textColor: EscomTheme.escomBlue,
                    ),
                  ],
                ),
              ),
            );
          }),

        const SizedBox(height: 14),
        const Text(
          '¿Ves un error? Contacta a tu responsable.',
          style: TextStyle(
            fontSize: 14,
            color: EscomTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

// Campo interactivo con estilo de entrada de formulario para abrir selectores de fecha u hora.
class _TappableFieldBox extends StatelessWidget {
  const _TappableFieldBox({
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF111C44) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFF24346B) : EscomTheme.fieldBorder,
            ),
          ),
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16,
              color: isDark ? Colors.white : EscomTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pantalla de detalle que se abre al seleccionar un alumno de servicio social
/// para agregar, editar o eliminar registros individuales de jornada.
class StudentHoursDetailScreen extends StatelessWidget {
  /// Crea una instancia de [StudentHoursDetailScreen].
  const StudentHoursDetailScreen({
    super.key,
    required this.student,
    required this.actor,
    required this.ticketsViewModel,
  });

  final UserModel student;
  final UserModel actor;
  final TicketsViewModel ticketsViewModel;

  // Muestra la hoja modal para registrar una jornada nueva o editar una existente, validando un rango horario válido.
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
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final checkInDt = compose(selectedDate, entryTime);
            final checkOutDt = compose(selectedDate, exitTime);
            final computedHours =
                SocialServiceHourModel.calculateHours(checkInDt, checkOutDt);
            final isValidRange = computedHours > 0 && computedHours <= 24;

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
                      title: existing == null
                          ? 'Registrar jornada'
                          : 'Editar jornada',
                      subtitle: '${student.fullName} · ${student.identifier}',
                      onBack: () => Navigator.of(ctx).pop(),
                    ),
                    _TappableFieldBox(
                      text: 'Fecha: ${EscomCatalog.formatDate(selectedDate)}',
                      onTap: () async {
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
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _TappableFieldBox(
                            text: 'Entrada: ${entryTime.format(ctx)}',
                            onTap: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: entryTime,
                              );
                              if (t != null) {
                                setSheetState(() => entryTime = t);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _TappableFieldBox(
                            text: 'Salida: ${exitTime.format(ctx)}',
                            onTap: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: exitTime,
                              );
                              if (t != null) {
                                setSheetState(() => exitTime = t);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Observaciones / actividad (opcional)',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isValidRange
                            ? EscomTheme.softBlue
                            : EscomTheme.highPriorityBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        isValidRange
                            ? 'Total calculado: ${computedHours.toStringAsFixed(2)} h'
                            : 'La hora de salida debe ser posterior a la entrada.',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isValidRange
                              ? EscomTheme.escomBlue
                              : EscomTheme.ipnGuinda,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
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
                      child: Text(
                        existing == null
                            ? 'Guardar ${computedHours.toStringAsFixed(1)} horas'
                            : 'Actualizar jornada',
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

  // Solicita confirmación antes de eliminar de forma permanente una jornada registrada.
  Future<void> _confirmDelete(
    BuildContext context,
    SocialServiceHourModel entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar jornada'),
        content: Text(
          '¿Eliminar el registro de ${entry.hours.toStringAsFixed(2)} h de ${student.fullName}?',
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
    final dateFmt = DateFormat('dd/MM/yyyy');
    final timeFmt = DateFormat('HH:mm');

    return ListenableBuilder(
      listenable: ticketsViewModel,
      builder: (context, _) {
        final entries = ticketsViewModel.hoursForStudent(student.id);
        final total = entries.fold<double>(0, (acc, e) => acc + e.hours);
        final progress =
            (total / EscomCatalog.targetSocialServiceHours).clamp(0.0, 1.0);

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              children: <Widget>[
                PocketScreenHeader(
                  title: student.fullName,
                  subtitle:
                      'Boleta ${student.identifier} · Historial de servicio social',
                  onBack: () => Navigator.of(context).pop(),
                ),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: EscomTheme.escomBlue,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Avance acumulado',
                        style: TextStyle(
                          color: EscomTheme.onNavyMuted,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${total.toStringAsFixed(1)} / 480 h',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: const Color(0xFF34436F),
                          color: const Color(0xFF74A6FF),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => _showAddOrEditDialog(context),
                  child: const Text('Registrar nueva jornada'),
                ),
                const SizedBox(height: 20),
                if (entries.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Text(
                      'Sin jornadas registradas para este alumno.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: EscomTheme.textSecondary),
                    ),
                  )
                else
                  ...entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          children: <Widget>[
                            const PocketPngIcon(
                              assetPath: 'assets/icons/clock_navy.png',
                              fallbackIcon: Icons.access_time_rounded,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${dateFmt.format(entry.checkIn.toLocal())} · ${entry.hours.toStringAsFixed(1)} h',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: EscomTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${timeFmt.format(entry.checkIn.toLocal())} – ${timeFmt.format(entry.checkOut.toLocal())} · ${entry.recordedByName}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: EscomTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Editar',
                              onPressed: () => _showAddOrEditDialog(
                                context,
                                existing: entry,
                              ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: EscomTheme.escomBlue,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Eliminar',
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
            ),
          ),
        );
      },
    );
  }
}
