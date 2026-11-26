import 'package:material_ui/material_ui.dart';

import '../../../../data/services/hardware_photo_service.dart';
import '../../../../domain/models/ticket_model.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../profile/views/profile_view.dart';
import '../../tickets/views/create_report_view.dart';
import '../view_models/tickets_view_model.dart';
import 'jefe_dashboard_view.dart';
import 'social_service_view.dart';
import 'student_home_view.dart';
import 'worker_tickets_view.dart';

/// Persistent navigation shell combining a Material 3 Bottom [NavigationBar]
/// and an institutional [Drawer] (RF3 Fluid Navigation).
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
  int _selectedIndex = 0;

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

  Future<void> _switchDemoRole(String email) async {
    Navigator.of(context).pop();
    final ok = await widget.authViewModel.login(
      emailOrIdentifier: email,
      password: 'EscomUdi2027!',
    );
    if (ok && widget.authViewModel.currentUser != null) {
      setState(() => _selectedIndex = 0);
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
        // Show snackbar feedback when a ticket is created, assigned, closed, or synced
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

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'UDI ESCOM • Incidencias',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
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
                tooltip: 'Actualizar tickets',
                onPressed: () =>
                    widget.ticketsViewModel.loadDashboardForUser(user),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          drawer: _buildInstitutionalDrawer(user),
          body: IndexedStack(
            index: _selectedIndex,
            children: <Widget>[
              _buildRolePrimaryView(user),
              ProfileView(
                authViewModel: widget.authViewModel,
                ticketsViewModel: widget.ticketsViewModel,
              ),
            ],
          ),
          floatingActionButton: (user.role == UserRole.alumno ||
                      user.role == UserRole.trabajadorUdi) &&
                  _selectedIndex == 0
              ? FloatingActionButton.extended(
                  backgroundColor: EscomTheme.escomBlue,
                  foregroundColor: Colors.white,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (_) => CreateReportView(
                          currentUser: user,
                          ticketsViewModel: widget.ticketsViewModel,
                          photoService: widget.photoService,
                          initialType: TicketType.malFuncionamiento,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  label: const Text('Nuevo Reporte'),
                )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (idx) {
              setState(() => _selectedIndex = idx);
            },
            destinations: <NavigationDestination>[
              NavigationDestination(
                icon: const Icon(Icons.confirmation_number_outlined),
                selectedIcon: const Icon(Icons.confirmation_number_rounded),
                label: user.role == UserRole.jefeUdi
                    ? 'Todos los Tickets'
                    : (user.role == UserRole.alumno
                        ? 'Mis Reportes'
                        : 'Tickets Asignados'),
              ),
              const NavigationDestination(
                icon: Icon(Icons.manage_accounts_outlined),
                selectedIcon: Icon(Icons.manage_accounts_rounded),
                label: 'Perfil y Mailtrap',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRolePrimaryView(UserModel user) {
    switch (user.role) {
      case UserRole.jefeUdi:
        return JefeDashboardView(
          currentUser: user,
          ticketsViewModel: widget.ticketsViewModel,
          photoService: widget.photoService,
        );
      case UserRole.trabajadorUdi:
        return WorkerTicketsView(
          currentUser: user,
          ticketsViewModel: widget.ticketsViewModel,
          photoService: widget.photoService,
        );
      case UserRole.servicioSocial:
        return SocialServiceView(
          currentUser: user,
          ticketsViewModel: widget.ticketsViewModel,
          photoService: widget.photoService,
        );
      case UserRole.alumno:
        return StudentHomeView(
          currentUser: user,
          ticketsViewModel: widget.ticketsViewModel,
          photoService: widget.photoService,
        );
    }
  }

  Widget _buildInstitutionalDrawer(UserModel user) {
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
              padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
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
              subtitle: const Text('Ver todos • Auto-asignar • Falla Global Red'),
              onTap: () => _switchDemoRole('jefe.udi@escom.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.engineering_outlined),
              title: const Text('Trabajador UDI (Ing. Carlos)'),
              subtitle: const Text('Ver asignados • Delegar S.S. • Cerrar'),
              onTap: () => _switchDemoRole('carlos.udi@escom.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text('Servicio Social (Diego)'),
              subtitle: const Text('Ver asignados • Cerrar con foto obligatoria'),
              onTap: () => _switchDemoRole('dhernandez2201@alumno.ipn.mx'),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Alumno ESCOM (Alejandro)'),
              subtitle: const Text('Reportar Equipo o Correo • Offline SQLite'),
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
