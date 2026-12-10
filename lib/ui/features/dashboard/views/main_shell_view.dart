import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/offline_sync_banner.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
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

/// Descriptor de una pantalla o utilidad independiente dentro de [MainShellView].
class _UdiMenuModule {
  const _UdiMenuModule({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.navTabIndex,
    required this.icon,
    required this.builder,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Índice de cuál de las 4 pestañas flotantes de Pocket UDI (`0..3`) se resalta al estar activo.
  final int navTabIndex;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Contenedor principal persistente de Pocket UDI alineado a la barra inferior flotante
/// de 4 pestañas de Figma (`Tab bar · centrado` en `#09184D` con selección activa `#203574`)
/// y pantallas limpias sin barra superior en `#F2F3F4` por rol, manteniendo cada módulo
/// auxiliar (`Incidencia global`, `Laboratorios`, `Horas S.S.` y `Speedtest ESCOM`)
/// a un toque desde `Inicio` y el cajón lateral.
class MainShellView extends StatefulWidget {
  /// Crea una vista contenedora [MainShellView].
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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String? _selectedModuleId;
  Timer? _notificationPollTimer;

  @override
  void initState() {
    super.initState();
    // Carga el tablero inicial y configura un sondeo periódico de notificaciones locales cada 12 s.
    final user = widget.authViewModel.currentUser;
    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.ticketsViewModel.loadDashboardForUser(user);
      });
    }
    _notificationPollTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) {
        final activeUser = widget.authViewModel.currentUser;
        if (activeUser != null) {
          widget.ticketsViewModel.syncUserPushNotifications(activeUser);
        }
      },
    );
  }

  @override
  void dispose() {
    _notificationPollTimer?.cancel();
    super.dispose();
  }

  /// Cambia el módulo activo mostrado en el cuerpo del shell.
  void _selectModule(String moduleId) {
    setState(() => _selectedModuleId = moduleId);
  }

  /// Construye los íconos de campana (con punto de alerta) y menú lateral en el encabezado de inicio.
  Widget _buildHomeTrailingActions(UserModel user) {
    final hasPendingApprovals = user.role == UserRole.jefeUdi &&
        widget.ticketsViewModel.pendingWorkerApprovals.isNotEmpty;
    final hasAlert = widget.ticketsViewModel.systemAlert.internetOutageActive ||
        hasPendingApprovals;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (hasPendingApprovals) {
              _selectModule('jefe_students');
            } else if (user.role == UserRole.jefeUdi) {
              _selectModule('jefe_outage');
            } else {
              widget.ticketsViewModel.loadDashboardForUser(user);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                const PocketPngIcon(
                  assetPath: 'assets/icons/bell.png',
                  fallbackIcon: Icons.notifications_none_rounded,
                  size: 24,
                ),
                if (hasAlert)
                  Positioned(
                    right: -1,
                    top: -1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: EscomTheme.ipnGuinda,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Menú de módulos',
          visualDensity: VisualDensity.compact,
          onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
          icon: const Icon(
            Icons.tune_rounded,
            color: EscomTheme.escomBlue,
            size: 22,
          ),
        ),
      ],
    );
  }

  /// Define las 4 pestañas de la barra inferior flotante según el [role] autenticado.
  List<PocketNavItem> _buildBottomTabsForRole(UserRole role) {
    switch (role) {
      case UserRole.jefeUdi:
        return const <PocketNavItem>[
          PocketNavItem(
            id: 'jefe_home',
            label: 'Inicio',
            activeAsset: 'assets/icons/nav_home_active.png',
            inactiveAsset: 'assets/icons/nav_home_inactive.png',
            fallbackIcon: Icons.home_outlined,
          ),
          PocketNavItem(
            id: 'jefe_tickets',
            label: 'Tickets',
            activeAsset: 'assets/icons/nav_ticket_active.png',
            inactiveAsset: 'assets/icons/nav_ticket_inactive.png',
            fallbackIcon: Icons.confirmation_number_outlined,
          ),
          PocketNavItem(
            id: 'jefe_students',
            label: 'Usuarios',
            activeAsset: 'assets/icons/nav_users_active.png',
            inactiveAsset: 'assets/icons/nav_users_inactive.png',
            fallbackIcon: Icons.people_outline_rounded,
          ),
          PocketNavItem(
            id: 'profile',
            label: 'Perfil',
            activeAsset: 'assets/icons/nav_user_active.png',
            inactiveAsset: 'assets/icons/nav_user_inactive.png',
            fallbackIcon: Icons.person_outline_rounded,
          ),
        ];

      case UserRole.trabajadorUdi:
        return const <PocketNavItem>[
          PocketNavItem(
            id: 'worker_home',
            label: 'Inicio',
            activeAsset: 'assets/icons/nav_home_active.png',
            inactiveAsset: 'assets/icons/nav_home_inactive.png',
            fallbackIcon: Icons.home_outlined,
          ),
          PocketNavItem(
            id: 'worker_tickets',
            label: 'Tickets',
            activeAsset: 'assets/icons/nav_ticket_active.png',
            inactiveAsset: 'assets/icons/nav_ticket_inactive.png',
            fallbackIcon: Icons.confirmation_number_outlined,
          ),
          PocketNavItem(
            id: 'lab_occupancy',
            label: 'Laboratorios',
            activeAsset: 'assets/icons/nav_lab_active.png',
            inactiveAsset: 'assets/icons/nav_lab_inactive.png',
            fallbackIcon: Icons.desktop_windows_outlined,
          ),
          PocketNavItem(
            id: 'profile',
            label: 'Perfil',
            activeAsset: 'assets/icons/nav_user_active.png',
            inactiveAsset: 'assets/icons/nav_user_inactive.png',
            fallbackIcon: Icons.person_outline_rounded,
          ),
        ];

      case UserRole.servicioSocial:
        return const <PocketNavItem>[
          PocketNavItem(
            id: 'ss_home',
            label: 'Inicio',
            activeAsset: 'assets/icons/nav_home_active.png',
            inactiveAsset: 'assets/icons/nav_home_inactive.png',
            fallbackIcon: Icons.home_outlined,
          ),
          PocketNavItem(
            id: 'ss_tickets',
            label: 'Tickets',
            activeAsset: 'assets/icons/nav_ticket_active.png',
            inactiveAsset: 'assets/icons/nav_ticket_inactive.png',
            fallbackIcon: Icons.confirmation_number_outlined,
          ),
          PocketNavItem(
            id: 'ss_hours',
            label: 'Mis horas',
            activeAsset: 'assets/icons/nav_clock_active.png',
            inactiveAsset: 'assets/icons/nav_clock_inactive.png',
            fallbackIcon: Icons.access_time_rounded,
          ),
          PocketNavItem(
            id: 'profile',
            label: 'Perfil',
            activeAsset: 'assets/icons/nav_user_active.png',
            inactiveAsset: 'assets/icons/nav_user_inactive.png',
            fallbackIcon: Icons.person_outline_rounded,
          ),
        ];

      case UserRole.alumno:
        return const <PocketNavItem>[
          PocketNavItem(
            id: 'student_home',
            label: 'Inicio',
            activeAsset: 'assets/icons/nav_home_active.png',
            inactiveAsset: 'assets/icons/nav_home_inactive.png',
            fallbackIcon: Icons.home_outlined,
          ),
          PocketNavItem(
            id: 'student_reports',
            label: 'Mis tickets',
            activeAsset: 'assets/icons/nav_ticket_active.png',
            inactiveAsset: 'assets/icons/nav_ticket_inactive.png',
            fallbackIcon: Icons.confirmation_number_outlined,
          ),
          PocketNavItem(
            id: 'student_create_report',
            label: 'Crear',
            activeAsset: 'assets/icons/nav_plus_active.png',
            inactiveAsset: 'assets/icons/nav_plus_inactive.png',
            fallbackIcon: Icons.add_rounded,
          ),
          PocketNavItem(
            id: 'profile',
            label: 'Perfil',
            activeAsset: 'assets/icons/nav_user_active.png',
            inactiveAsset: 'assets/icons/nav_user_inactive.png',
            fallbackIcon: Icons.person_outline_rounded,
          ),
        ];
    }
  }

  /// Construye la lista de módulos navegables disponibles para [user] y su rol.
  List<_UdiMenuModule> _buildModulesForUser(UserModel user) {
    final trailing = _buildHomeTrailingActions(user);

    switch (user.role) {
      case UserRole.jefeUdi:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'jefe_home',
            title: 'Inicio · Jefatura UDI',
            subtitle: 'Resumen de jornada, accesos rápidos y tickets activos',
            navTabIndex: 0,
            icon: Icons.home_outlined,
            builder: (_) => JefeDashboardView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: true,
              headerTrailing: trailing,
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'jefe_tickets',
            title: 'Todos los tickets',
            subtitle: 'Búsqueda, filtros y asignación de personal',
            navTabIndex: 1,
            icon: Icons.confirmation_number_outlined,
            builder: (_) => JefeDashboardView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: false,
              onBackToHome: () => _selectModule('jefe_home'),
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'jefe_students',
            title: 'Usuarios y roles',
            subtitle: 'Cambiar rol Comunidad ESCOM ↔ Servicio social',
            navTabIndex: 2,
            icon: Icons.people_outline_rounded,
            builder: (_) => JefeStudentsMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'jefe_outage',
            title: 'Incidencia global',
            subtitle: 'Publicar aviso global de red para el campus',
            navTabIndex: 1,
            icon: Icons.wifi_tethering_error_rounded,
            builder: (_) => GlobalOutageMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'lab_occupancy',
            title: 'Laboratorios',
            subtitle: 'Disponibilidad y tabla diaria por Hora ESCOM',
            navTabIndex: 0,
            icon: Icons.desktop_windows_outlined,
            builder: (_) => LabOccupancyMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'social_hours',
            title: 'Registrar horas',
            subtitle: 'Control de servicio social y trabajador encargado',
            navTabIndex: 2,
            icon: Icons.access_time_rounded,
            builder: (_) => SocialServiceHoursMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            subtitle: 'Diagnóstico udi.escom.ipn.mx/speedtest',
            navTabIndex: 0,
            icon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(
              currentUser: user,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi perfil',
            subtitle: 'Cuenta institucional y permisos de jefatura',
            navTabIndex: 3,
            icon: Icons.person_outline_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('jefe_home'),
            ),
          ),
        ];

      case UserRole.trabajadorUdi:
        final canRegisterHours =
            widget.ticketsViewModel.canUserManageSocialServiceHours(user);
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'worker_home',
            title: 'Inicio · Trabajador UDI',
            subtitle: 'Jornada en resumen, accesos rápidos y tickets',
            navTabIndex: 0,
            icon: Icons.home_outlined,
            builder: (_) => WorkerTicketsView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: true,
              headerTrailing: trailing,
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'worker_tickets',
            title: 'Mis tickets',
            subtitle: 'Delegar a servicio social y cerrar con foto',
            navTabIndex: 1,
            icon: Icons.confirmation_number_outlined,
            builder: (_) => WorkerTicketsView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: false,
              onBackToHome: () => _selectModule('worker_home'),
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'worker_create_ticket',
            title: 'Crear ticket',
            subtitle: 'Reportar PC (1–37), Proyector o A/C',
            navTabIndex: 1,
            icon: Icons.add_circle_outline_rounded,
            builder: (_) => CreateReportView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              initialType: TicketType.malFuncionamiento,
              embeddedInMenu: true,
              onBack: () => _selectModule('worker_home'),
              onReportCreated: () => _selectModule('worker_tickets'),
            ),
          ),
          _UdiMenuModule(
            id: 'lab_occupancy',
            title: 'Laboratorios',
            subtitle: 'Disponibilidad por bloque de Hora ESCOM',
            navTabIndex: 2,
            icon: Icons.desktop_windows_outlined,
            builder: (_) => LabOccupancyMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('worker_home'),
            ),
          ),
          if (canRegisterHours)
            _UdiMenuModule(
              id: 'social_hours',
              title: 'Registrar horas',
              subtitle: 'Control de entrada y salida de servicio social',
              navTabIndex: 1,
              icon: Icons.access_time_rounded,
              builder: (_) => SocialServiceHoursMenuView(
                currentUser: user,
                ticketsViewModel: widget.ticketsViewModel,
                onBack: () => _selectModule('worker_home'),
              ),
            ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            subtitle: 'Diagnóstico udi.escom.ipn.mx/speedtest',
            navTabIndex: 0,
            icon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(
              currentUser: user,
              onBack: () => _selectModule('worker_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi perfil',
            subtitle: 'Datos institucionales y seguridad',
            navTabIndex: 3,
            icon: Icons.person_outline_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('worker_home'),
            ),
          ),
        ];

      case UserRole.servicioSocial:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'ss_home',
            title: 'Inicio · Servicio social',
            subtitle: 'Resumen, mis horas y apoyo del equipo',
            navTabIndex: 0,
            icon: Icons.home_outlined,
            builder: (_) => SocialServiceView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: true,
              headerTrailing: trailing,
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'ss_tickets',
            title: 'Mis tickets',
            subtitle: 'Solicitar apoyo y cerrar con evidencia',
            navTabIndex: 1,
            icon: Icons.confirmation_number_outlined,
            builder: (_) => SocialServiceView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: false,
              onBackToHome: () => _selectModule('ss_home'),
              onOpenModule: _selectModule,
            ),
          ),
          _UdiMenuModule(
            id: 'ss_hours',
            title: 'Mis horas',
            subtitle: 'Avance hacia 480 h y registro de jornadas',
            navTabIndex: 2,
            icon: Icons.access_time_rounded,
            builder: (_) => SocialServiceHoursMenuView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('ss_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'speedtest',
            title: 'Speedtest ESCOM',
            subtitle: 'Diagnóstico udi.escom.ipn.mx/speedtest',
            navTabIndex: 0,
            icon: Icons.speed_rounded,
            builder: (_) => EscomSpeedtestMenuView(
              currentUser: user,
              onBack: () => _selectModule('ss_home'),
            ),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi perfil',
            subtitle: 'Cuenta institucional y preferencias',
            navTabIndex: 3,
            icon: Icons.person_outline_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('ss_home'),
            ),
          ),
        ];

      case UserRole.alumno:
        return <_UdiMenuModule>[
          _UdiMenuModule(
            id: 'student_home',
            title: 'Inicio · Comunidad ESCOM',
            subtitle: 'Resumen de tus tickets y actividad reciente',
            navTabIndex: 0,
            icon: Icons.home_outlined,
            builder: (_) => StudentHomeView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: true,
              headerTrailing: trailing,
              onNavigateToReportMenu: () =>
                  _selectModule('student_create_report'),
              onNavigateToTicketsTab: () => _selectModule('student_reports'),
            ),
          ),
          _UdiMenuModule(
            id: 'student_reports',
            title: 'Mis tickets',
            subtitle: 'Consulta y filtra todas tus solicitudes',
            navTabIndex: 1,
            icon: Icons.confirmation_number_outlined,
            builder: (_) => StudentHomeView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              isHomeOverview: false,
              onBackToHome: () => _selectModule('student_home'),
              onNavigateToReportMenu: () =>
                  _selectModule('student_create_report'),
            ),
          ),
          _UdiMenuModule(
            id: 'student_create_report',
            title: 'Crear ticket',
            subtitle: 'Equipos de laboratorio o correo institucional',
            navTabIndex: 2,
            icon: Icons.add_circle_outline_rounded,
            builder: (_) => CreateReportView(
              currentUser: user,
              ticketsViewModel: widget.ticketsViewModel,
              photoService: widget.photoService,
              initialType: TicketType.malFuncionamiento,
              embeddedInMenu: true,
              onBack: () => _selectModule('student_home'),
              onReportCreated: () => _selectModule('student_reports'),
            ),
          ),
          _UdiMenuModule(
            id: 'profile',
            title: 'Mi perfil',
            subtitle: 'Información de cuenta y privacidad',
            navTabIndex: 3,
            icon: Icons.person_outline_rounded,
            builder: (_) => ProfileView(
              authViewModel: widget.authViewModel,
              ticketsViewModel: widget.ticketsViewModel,
              onBack: () => _selectModule('student_home'),
            ),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    // Carga el tablero inicial y configura un sondeo periódico de notificaciones locales cada 12 s.
    final user = widget.authViewModel.currentUser;
    if (user == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        // Despliega mensajes de retroalimentación o error del ViewModel como SnackBars flotantes después del frame.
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
        final bottomTabs = _buildBottomTabsForRole(user.role);

        // Si el módulo elegido ya no existe para el rol actual, regresa al primero (Inicio).
        int activeModuleIndex =
            modules.indexWhere((m) => m.id == _selectedModuleId);
        if (activeModuleIndex < 0) {
          activeModuleIndex = 0;
        }
        final activeModule = modules[activeModuleIndex];

        return Scaffold(
          key: _scaffoldKey,
          endDrawer: _buildPocketDrawer(
            user: user,
            modules: modules,
            activeModuleId: activeModule.id,
          ),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                if (!widget.ticketsViewModel.isOnline ||
                    widget.ticketsViewModel.pendingOfflineReports.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                    child: OfflineSyncBanner(
                      isOnline: widget.ticketsViewModel.isOnline,
                      pendingOfflineCount:
                          widget.ticketsViewModel.pendingOfflineReports.length,
                      isSyncing: widget.ticketsViewModel.isSyncingOffline,
                      onSyncNow: () =>
                          widget.ticketsViewModel.syncOfflineReportsNow(user),
                    ),
                  ),
                Expanded(
                  child: KeyedSubtree(
                    key: ValueKey<String>('${user.id}_${activeModule.id}'),
                    child: activeModule.builder(context),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: PocketFloatingNavBar(
            items: bottomTabs,
            selectedIndex: activeModule.navTabIndex,
            onSelectIndex: (tabIdx) {
              _selectModule(bottomTabs[tabIdx].id);
            },
          ),
        );
      },
    );
  }

  /// Construye el cajón lateral derecho con la identidad del usuario y accesos a todos sus módulos.
  Widget _buildPocketDrawer({
    required UserModel user,
    required List<_UdiMenuModule> modules,
    required String activeModuleId,
  }) {
    return Drawer(
      backgroundColor: EscomTheme.canvasGray,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: EscomTheme.escomBlue,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Pocket UDI · ESCOM',
                          style: TextStyle(
                            color: EscomTheme.onNavyTag,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          user.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${user.role.displayName} · ${user.identifier}',
                          style: const TextStyle(
                            color: EscomTheme.onNavyMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PocketMascotImage(width: 54, height: 66),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'Módulos disponibles',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: EscomTheme.escomBlue,
                ),
              ),
            ),
            ...modules.map((m) {
              final selected = m.id == activeModuleId;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: selected ? EscomTheme.softBlue : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      m.icon,
                      color: selected
                          ? EscomTheme.escomCyan
                          : EscomTheme.escomBlue,
                    ),
                    title: Text(
                      m.title,
                      style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 14,
                        color: EscomTheme.escomBlue,
                      ),
                    ),
                    subtitle: Text(
                      m.subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: EscomTheme.textSecondary,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      _selectModule(m.id);
                    },
                  ),
                ),
              );
            }),
            const Divider(height: 24),
            PocketSoftBlueButton(
              label: 'Cerrar sesión',
              onPressed: () {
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
