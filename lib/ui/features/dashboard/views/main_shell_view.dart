import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../alerts/views/global_outage_menu_view.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../diagnostics/views/escom_speedtest_menu_view.dart';
import '../../laboratories/views/lab_occupancy_menu_view.dart';
import '../../profile/views/profile_view.dart';
import '../../social_service/views/social_service_hours_menu_view.dart';
import '../../students/views/jefe_students_menu_view.dart';
import '../../tickets/views/create_report_view.dart';
import '../view_models/tickets_view_model.dart';
import 'jefe_dashboard_view.dart';
import 'social_service_view.dart';
import 'student_home_view.dart';
import 'worker_tickets_view.dart';

/// Descriptor for an independent utility menu inside [MainShellView].
class _UdiMenuModule {
  const _UdiMenuModule({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.subtitle,
    required this.icon,
    required this.selectedIcon,
    required this.builder,
  });

  final String id;
  final String title;
  final String shortLabel;
  final String subtitle;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

/// Modular persistent navigation shell providing **one dedicated menu per
/// utility** according to the authenticated user's role:
/// - `jefe_udi`: Tickets UDI, Incidencia Global, Alumnos y Roles,
///   Ocupación Labs, Horas Servicio, Speedtest ESCOM, Mi Perfil.
/// - `trabajador_udi`: Mis Tickets, Levantar Ticket, Ocupación Labs,
///   Horas Servicio (only for the worker designated by Jefe UDI),
///   Speedtest ESCOM, Mi Perfil.
/// - `servicio_social`: Mis Tickets, Mis Horas, Speedtest ESCOM, Mi Perfil.
/// - `alumno`: Mis Reportes, Levantar Reporte, Mi Perfil (Speedtest excluded).
class MainShellView extends StatefulWidget {
  /// Creates a [MainShellView].
  const MainShellView({
    super.key,
    required this.authViewModel,
    required this.ticketsViewModel,
    required this.photoService,
  });

  final AuthViewModel authViewModel;
  final TicketsViewModel ticketsViewModel;
  final HardwarePhotoService photoService;

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  String? _selectedModuleId;

  @override
  void initState() {
    super.initState();
    final user = widget.authViewModel.currentUser;
    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.ticketsViewModel.loadDashboardForUser(user);
      });
    }
  }

  void _selectModule(String moduleId) {
    setState(() => _selectedModuleId = moduleId);
  }

  List<_UdiMenuModule> _buildModulesForUser(UserModel user) {
    switch (user.role) {
      case UserRole.jefeUdi:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'jefe_tickets',
            title: 'Tickets UDI',
            shortLabel: 'Tickets',
            subtitle: 'Abiertos, asignados, cerrados y auto-asignación',
            icon: Icons.confirmation_number_outlined,
            selectedIcon: Icons.confirmation_number_rounded,
            builder: (_) => JefeDashboardView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
            ),
          ),
          _UdiMenuModule(
            id: 'jefe_outage',
            title: 'Incidencia Global',
            shortLabel: 'Red Global',
            subtitle: 'Aviso global de falla en internet para alumnos',
            icon: Icons.wifi_tethering_error_rounded,
            selectedIcon: Icons.wifi_off_rounded,
            builder: (_) => GlobalOutageMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          _UdiMenuModule(
            id: 'jefe_students',
            title: 'Alumnos y Roles',
            shortLabel: 'Alumnos',
            subtitle: 'Buscar por nombre y cambiar Alumno ↔ Servicio Social',
            icon: Icons.person_search_outlined,
            selectedIcon: Icons.person_search_rounded,
            builder: (_) => JefeStudentsMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          _UdiMenuModule(
            id: 'lab_occupancy',
            title: 'Ocupación de Laboratorios',
            shortLabel: 'Labs',
            subtitle: 'Tabla por día y registro dicotómico por Hora ESCOM',
            icon: Icons.table_chart_outlined,
            selectedIcon: Icons.table_chart_rounded,
            builder: (_) => LabOccupancyMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          _UdiMenuModule(
            id: 'social_hours',
            title: 'Horas de Servicio Social',
            shortLabel: 'Horas S.S.',
            subtitle: 'Tabla de alumnos, encargado y registro entrada/salida',
            icon: Icons.more_time_rounded,
            selectedIcon: Icons.watch_later_rounded,
            builder: (_) => SocialServiceHoursMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            shortLabel: 'Speedtest',
            subtitle: 'Diagnóstico embebido udi.escom.ipn.mx/speedtest',
            icon: Icons.speed_outlined,
            selectedIcon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(currentUser: user),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi Perfil',
            shortLabel: 'Perfil',
            subtitle: 'Datos institucionales, contraseña y bitácora Mailtrap',
            icon: Icons.manage_accounts_outlined,
            selectedIcon: Icons.manage_accounts_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
        ];

      case UserRole.trabajadorUdi:
        final canRegisterHours =
            widget.ticketsViewModel.canUserManageSocialServiceHours(user);
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'worker_tickets',
            title: 'Mis Tickets Asignados',
            shortLabel: 'Tickets',
            subtitle: 'Delegar a Servicio Social y cerrar con foto',
            icon: Icons.confirmation_number_outlined,
            selectedIcon: Icons.confirmation_number_rounded,
            builder: (_) => WorkerTicketsView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
            ),
          ),
          _UdiMenuModule(
            id: 'worker_create_ticket',
            title: 'Levantar Ticket',
            shortLabel: 'Levantar',
            subtitle: 'Reportar PC (1-37), Proyector o A/C en laboratorio',
            icon: Icons.add_photo_alternate_outlined,
            selectedIcon: Icons.add_photo_alternate_rounded,
            builder: (_) => CreateReportView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              initialType: TicketType.malFuncionamiento,
              embeddedInMenu: true,
              onReportCreated: () => _selectModule('worker_tickets'),
            ),
          ),
          _UdiMenuModule(
            id: 'lab_occupancy',
            title: 'Ocupación de Laboratorios',
            shortLabel: 'Labs',
            subtitle: 'Señalar laboratorio ocupado o libre por Hora ESCOM',
            icon: Icons.meeting_room_outlined,
            selectedIcon: Icons.meeting_room_rounded,
            builder: (_) => LabOccupancyMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          if (canRegisterHours)
            _UdiMenuModule(
              id: 'social_hours',
              title: 'Horas de Servicio Social',
              shortLabel: 'Horas S.S.',
              subtitle: 'Tabla de servicios y registro de entrada y salida',
              icon: Icons.more_time_rounded,
              selectedIcon: Icons.watch_later_rounded,
              builder: (_) => SocialServiceHoursMenuView(
                currentUser: user,
                ticketsViewModel: widget.ticketsViewModel,
              ),
            ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            shortLabel: 'Speedtest',
            subtitle: 'Diagnóstico embebido udi.escom.ipn.mx/speedtest',
            icon: Icons.speed_outlined,
            selectedIcon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(currentUser: user),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi Perfil',
            shortLabel: 'Perfil',
            subtitle: 'Datos institucionales y cambio de contraseña',
            icon: Icons.manage_accounts_outlined,
            selectedIcon: Icons.manage_accounts_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
        ];

      case UserRole.servicioSocial:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'ss_tickets',
            title: 'Mis Tickets Asignados',
            shortLabel: 'Tickets',
            subtitle: 'Solicitar ayuda UDI y cerrar tickets con foto',
            icon: Icons.assignment_outlined,
            selectedIcon: Icons.assignment_rounded,
            builder: (_) => SocialServiceView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
            ),
          ),
          _UdiMenuModule(
            id: 'ss_hours',
            title: 'Mis Horas de Servicio',
            shortLabel: 'Mis Horas',
            subtitle: 'Avance hacia 480 h y bitácora de entrada/salida',
            icon: Icons.access_time_outlined,
            selectedIcon: Icons.access_time_filled_rounded,
            builder: (_) => SocialServiceHoursMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            shortLabel: 'Speedtest',
            subtitle: 'Diagnóstico embebido udi.escom.ipn.mx/speedtest',
            icon: Icons.speed_outlined,
            selectedIcon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(currentUser: user),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi Perfil',
            shortLabel: 'Perfil',
            subtitle: 'Datos institucionales y seguridad de cuenta',
            icon: Icons.manage_accounts_outlined,
            selectedIcon: Icons.manage_accounts_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
        ];

      case UserRole.alumno:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'student_reports',
            title: 'Mis Reportes',
            shortLabel: 'Reportes',
            subtitle: 'Seguimiento de reportes de laboratorio y correo',
            icon: Icons.confirmation_number_outlined,
            selectedIcon: Icons.confirmation_number_rounded,
            builder: (_) => StudentHomeView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              onNavigateToReportMenu: () =>
                  _selectModule('student_create_report'),
            ),
          ),
          _UdiMenuModule(
            id: 'student_create_report',
            title: 'Levantar Reporte',
            shortLabel: 'Reportar',
            subtitle: 'PC (1-37), Proyector, A/C o pérdida de correo',
            icon: Icons.add_circle_outline_rounded,
            selectedIcon: Icons.add_circle_rounded,
            builder: (_) => CreateReportView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              initialType: TicketType.malFuncionamiento,
              embeddedInMenu: true,
              onReportCreated: () => _selectModule('student_reports'),
            ),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi Perfil',
            shortLabel: 'Perfil',
            subtitle: 'Datos de boleta, contraseña y eliminar perfil',
            icon: Icons.manage_accounts_outlined,
            selectedIcon: Icons.manage_accounts_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
            ),
          ),
        ];
    }
  }

  Future<void> _switchDemoRole(String email) async {
    Navigator.of(context).pop();
    final ok = await widget.authViewModel.login(
      emailOrIdentifier: email,
      password: 'EscomUdi2027!',
    );
    if (ok && widget.authViewModel.currentUser != null) {
      setState(() => _selectedModuleId = null);
      await widget.ticketsViewModel.loadDashboardForUser(
        widget.authViewModel.currentUser!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authViewModel.currentUser;
    if (user == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final feedback = widget.ticketsViewModel.lastFeedbackMessage;
        if (feedback != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(feedback),
                behavior: SnackBarBehavior.floating,
                backgroundColor: EscomTheme.escomBlue,
              ),
            );
            widget.ticketsViewModel.clearFeedback();
          });
        }

        final error = widget.ticketsViewModel.errorMessage;
        if (error != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(error),
                behavior: SnackBarBehavior.floating,
                backgroundColor: EscomTheme.outageAlertRed,
              ),
            );
            widget.ticketsViewModel.clearFeedback();
          });
        }

        final modules = _buildModulesForUser(user);
        int activeIndex = modules.indexWhere((m) => m.id == _selectedModuleId);
        if (activeIndex < 0) {
          activeIndex = 0;
        }
        final activeModule = modules[activeIndex];

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'UDI ESCOM • ${activeModule.title}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text(
                  '${user.role.displayName} • ${user.fullName}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              IconButton(
                tooltip: 'Actualizar datos',
                onPressed: () =>
                    widget.ticketsViewModel.loadDashboardForUser(user),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          drawer: _buildInstitutionalDrawer(
            user: user,
            modules: modules,
            activeModuleId: activeModule.id,
          ),
          body: KeyedSubtree(
            key: ValueKey<String>('${user.id}_${activeModule.id}'),
            child: activeModule.builder(context),
          ),
          bottomNavigationBar: _AdaptiveModuleBottomBar(
            modules: modules,
            selectedIndex: activeIndex,
            onSelectIndex: (idx) => _selectModule(modules[idx].id),
          ),
        );
      },
    );
  }

  Widget _buildInstitutionalDrawer({
    required UserModel user,
    required List<_UdiMenuModule> modules,
    required String activeModuleId,
  }) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              color: EscomTheme.escomBlue,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.dns_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    '${user.role.displayName} • ${user.identifier}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                'MENÚS POR UTILIDAD (MODULAR)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
            ...modules.map((m) {
              final selected = m.id == activeModuleId;
              return ListTile(
                selected: selected,
                selectedTileColor: EscomTheme.escomBlue.withValues(alpha: 0.09),
                leading: Icon(
                  selected ? m.selectedIcon : m.icon,
                  color: selected ? EscomTheme.escomBlue : null,
                ),
                title: Text(
                  m.title,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  m.subtitle,
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _selectModule(m.id);
                },
              );
            }),
            const Divider(),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Text(
                'CAMBIO RÁPIDO DE USUARIO (DEMO EN VIVO)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Jefe de la UDI'),
              subtitle: const Text('7 menús modulares • Tabla diaria • Horas'),
              onTap: () => _switchDemoRole('jefe.udi@escom.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.engineering_outlined),
              title: const Text('Trabajador UDI (Ing. Carlos)'),
              subtitle: const Text('Encargado inicial de Horas • Labs • Speedtest'),
              onTap: () => _switchDemoRole('carlos.udi@escom.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.engineering_outlined),
              title: const Text('Trabajador UDI (Ing. Laura)'),
              subtitle: const Text('Tickets • Levantar • Labs • Speedtest'),
              onTap: () => _switchDemoRole('laura.udi@escom.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text('Servicio Social (Diego)'),
              subtitle: const Text('Tickets • Mis Horas • Speedtest'),
              onTap: () => _switchDemoRole('dhernandez2201@alumno.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Alumno ESCOM (Alejandro)'),
              subtitle: const Text('Mis Reportes • Levantar Reporte • Perfil'),
              onTap: () => _switchDemoRole('aramirez2405@alumno.ipn.mx'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: EscomTheme.outageAlertRed,
              ),
              title: const Text(
                'Cerrar Sesión Segura',
                style: TextStyle(color: EscomTheme.outageAlertRed),
              ),
              onTap: () {
                Navigator.of(context).pop();
                widget.authViewModel.logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AdaptiveModuleBottomBar extends StatelessWidget {
  const _AdaptiveModuleBottomBar({
    required this.modules,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final List<_UdiMenuModule> modules;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    if (modules.length <= 5) {
      return NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelectIndex,
        destinations: modules
            .map(
              (m) => NavigationDestination(
                icon: Icon(m.icon),
                selectedIcon: Icon(m.selectedIcon),
                label: m.shortLabel,
              ),
            )
            .toList(),
      );
    }

    // Scrollable modular bar for roles with >5 utility menus (e.g. Jefe UDI = 7, Designated Worker = 6)
    return Material(
      elevation: 6,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Container(
          height: 68,
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: List<Widget>.generate(modules.length, (idx) {
                final m = modules[idx];
                final isSelected = idx == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onSelectIndex(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? EscomTheme.escomBlue.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            isSelected ? m.selectedIcon : m.icon,
                            size: 22,
                            color: isSelected
                                ? EscomTheme.escomBlue
                                : const Color(0xFF64748B),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.shortLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: isSelected
                                  ? EscomTheme.escomBlue
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
