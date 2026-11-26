import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/udi_operations_models.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/internet_outage_banner.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../../core/widgets/ticket_card_widget.dart';
import '../../tickets/views/close_ticket_modal.dart';
import '../../tickets/views/create_report_view.dart';
import '../../tickets/views/ticket_detail_view.dart';
import '../view_models/tickets_view_model.dart';

/// View for UDI Workers (`trabajador_udi`):
/// - Registers hours for Social Service students (`servicio_social`).
/// - Registers which ESCOM laboratories are currently occupied or available.
/// - Lifts new tickets with mandatory photo evidence.
/// - Assigns tickets to Social Service students.
/// - Closes tickets with mandatory finished-work photo evidence.
class WorkerTicketsView extends StatelessWidget {
  /// Creates a [WorkerTicketsView].
  const WorkerTicketsView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  void _openCreateTicket(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => CreateReportView(
          currentUser: currentUser,
          ticketsViewModel: ticketsViewModel,
          photoService: photoService,
          initialType: TicketType.malFuncionamiento,
        ),
      ),
    );
  }

  Future<void> _showRecordHoursSheet(BuildContext context) async {
    final students = ticketsViewModel.socialServiceStudents;
    if (students.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay alumnos de servicio social registrados.'),
        ),
      );
      return;
    }

    UserModel selectedStudent = students.first;
    final hoursCtrl = TextEditingController(text: '4.0');
    final activityCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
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
                    const Text(
                      'Registrar Horas de Servicio Social',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Selecciona al alumno de servicio social y registra las horas trabajadas en la UDI:',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<UserModel>(
                      initialValue: selectedStudent,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Alumno de Servicio Social',
                        prefixIcon: Icon(Icons.school_outlined),
                      ),
                      items: students
                          .map(
                            (s) => DropdownMenuItem<UserModel>(
                              value: s,
                              child: Text(
                                '${s.fullName} (${s.identifier})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedStudent = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: hoursCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Horas Trabajadas (Ej. 4.0)',
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: activityCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Actividad Realizada en la UDI',
                        hintText:
                            'Ej. Mantenimiento de equipos y soporte en Lab 2...',
                        prefixIcon: Icon(Icons.description_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final hrs =
                            double.tryParse(hoursCtrl.text.trim()) ?? 0.0;
                        final desc = activityCtrl.text.trim();
                        if (hrs <= 0 || desc.isEmpty) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Ingresa una cantidad de horas válida (> 0) y la actividad realizada.',
                              ),
                            ),
                          );
                          return;
                        }
                        final ok = await ticketsViewModel
                            .recordHoursForSocialService(
                          student: selectedStudent,
                          worker: currentUser,
                          hours: hrs,
                          activityDescription: desc,
                        );
                        if (ok && ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                      },
                      icon: const Icon(Icons.add_task_rounded),
                      label: const Text('Guardar Registro de Horas'),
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

  Future<void> _showLaboratoriesOccupancySheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: ticketsViewModel,
          builder: (context, _) {
            final labs = ticketsViewModel.laboratories;
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Registro de Laboratorios Ocupados • ESCOM',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Marca qué laboratorios están ocupados o disponibles en este momento:',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: labs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final lab = labs[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: lab.isOccupied
                                ? EscomTheme.outageAlertRed
                                    .withValues(alpha: 0.14)
                                : EscomTheme.successGreen
                                    .withValues(alpha: 0.14),
                            child: Icon(
                              lab.isOccupied
                                  ? Icons.lock_clock_rounded
                                  : Icons.check_circle_outline_rounded,
                              color: lab.isOccupied
                                  ? EscomTheme.outageAlertRed
                                  : EscomTheme.successGreen,
                            ),
                          ),
                          title: Text(
                            lab.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            lab.isOccupied
                                ? 'OCUPADO • Grupo: ${lab.occupiedByGroup ?? "General"} (${lab.subjectOrReason ?? "Clase / Práctica"})'
                                : 'DISPONIBLE • Actualizado por ${lab.updatedByName ?? "UDI"}',
                            style: TextStyle(
                              fontSize: 12,
                              color: lab.isOccupied
                                  ? EscomTheme.outageAlertRed
                                  : EscomTheme.successGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: Switch(
                            value: lab.isOccupied,
                            activeThumbColor: EscomTheme.outageAlertRed,
                            onChanged: (occupied) => _promptLabDetailsOrToggle(
                              context,
                              lab,
                              occupied,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _promptLabDetailsOrToggle(
    BuildContext context,
    LaboratoryStatusModel lab,
    bool markOccupied,
  ) async {
    if (!markOccupied) {
      await ticketsViewModel.updateLaboratoryOccupancy(
        labId: lab.id,
        isOccupied: false,
        updatedByName: currentUser.fullName,
      );
      return;
    }

    final groupCtrl =
        TextEditingController(text: lab.occupiedByGroup ?? '3CM2');
    final subjectCtrl = TextEditingController(
      text: lab.subjectOrReason ?? 'Práctica de Laboratorio',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) {
        return AlertDialog(
          title: Text('Marcar Ocupado: ${lab.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: groupCtrl,
                decoration: const InputDecoration(
                  labelText: 'Grupo o Docente (Ej. 3CM2)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subjectCtrl,
                decoration: const InputDecoration(
                  labelText: 'Materia o Motivo de Ocupación',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dCtx).pop(true),
              child: const Text('Registrar Ocupado'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ticketsViewModel.updateLaboratoryOccupancy(
        labId: lab.id,
        isOccupied: true,
        occupiedByGroup: groupCtrl.text.trim(),
        subjectOrReason: subjectCtrl.text.trim(),
        updatedByName: currentUser.fullName,
      );
    }
  }

  Future<void> _showAssignSocialServiceSheet(
    BuildContext context,
    TicketModel ticket,
  ) async {
    final students = ticketsViewModel.socialServiceStudents;
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Delegar ${ticket.folio} a Alumno de Servicio Social',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Selecciona al alumno de servicio social que atenderá la incidencia:',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ...students.map((student) {
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF0D9488),
                    child: Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    student.fullName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle:
                      Text('Boleta: ${student.identifier} • ${student.email}'),
                  trailing: Text(
                    '${student.activeAssignedTickets} activos',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await ticketsViewModel.assignToSocialService(
                      ticketId: ticket.id,
                      socialServiceUserId: student.id,
                    );
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openCloseModal(BuildContext context, TicketModel ticket) async {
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
    final tickets = ticketsViewModel.filteredTickets;
    final occupiedLabsCount =
        ticketsViewModel.laboratories.where((l) => l.isOccupied).length;

    return RefreshIndicator(
      onRefresh: () => ticketsViewModel.loadDashboardForUser(currentUser),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          InternetOutageBanner(alert: ticketsViewModel.systemAlert),
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Panel de Trabajador UDI • ${currentUser.fullName}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Funciones operativas: Registrar horas de servicio social, registrar laboratorios ocupados, levantar tickets, asignar a servicio social y cerrar reportes con foto.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: () => _openCreateTicket(context),
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 18,
                        ),
                        label: const Text('Levantar Ticket'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _showRecordHoursSheet(context),
                        icon: const Icon(Icons.more_time_rounded, size: 18),
                        label: const Text('Registrar Horas S. Social'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showLaboratoriesOccupancySheet(context),
                        icon: const Icon(Icons.meeting_room_outlined, size: 18),
                        label: Text(
                          'Laboratorios Ocupados ($occupiedLabsCount/${ticketsViewModel.laboratories.length})',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          TextField(
            onChanged: ticketsViewModel.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Filtrar mis tickets asignados...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          if (ticketsViewModel.isLoading)
            const SkeletonLoader()
          else if (tickets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.inbox_outlined,
                      size: 42,
                      color: Color(0xFF94A3B8),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No tienes tickets asignados en este momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            )
          else
            ...tickets.map((ticket) {
              return TicketCardWidget(
                ticket: ticket,
                currentUserRole: currentUser.role,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TicketDetailView(
                        ticketId: ticket.id,
                        currentUser: currentUser,
                        ticketsViewModel: ticketsViewModel,
                        photoService: photoService,
                      ),
                    ),
                  );
                },
                onAssignSocialService: () =>
                    _showAssignSocialServiceSheet(context, ticket),
                onCloseTicket: () => _openCloseModal(context, ticket),
              );
            }),
        ],
      ),
    );
  }
}
