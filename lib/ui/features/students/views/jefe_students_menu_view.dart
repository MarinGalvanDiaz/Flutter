import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Administrador de usuarios y roles en Pocket UDI (Frame `10 · Usuarios y roles`) para la jefatura:
/// - Encabezado `"Usuarios y roles"` con barra de búsqueda por nombre, boleta o correo
/// - Aprobación o rechazo de trabajadores UDI con correo verificado
/// - Tarjetas de usuario y editor `"Cambiar tipo de usuario"` entre `Comunidad ESCOM` y `Servicio social`
class JefeStudentsMenuView extends StatefulWidget {
  /// Crea una instancia de [JefeStudentsMenuView].
  const JefeStudentsMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
    this.onBack,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;
  final VoidCallback? onBack;

  @override
  State<JefeStudentsMenuView> createState() => _JefeStudentsMenuViewState();
}

class _JefeStudentsMenuViewState extends State<JefeStudentsMenuView> {
  final TextEditingController _searchController = TextEditingController();
  UserRole? _roleFilter;
  String? _selectedUserId;
  UserRole? _stagedRole;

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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        final q = _searchController.text.trim().toLowerCase();
        final pendingWorkers = widget.ticketsViewModel.pendingWorkerApprovals
            .where((w) {
          if (q.isEmpty) return true;
          return w.fullName.toLowerCase().contains(q) ||
              w.identifier.toLowerCase().contains(q) ||
              w.email.toLowerCase().contains(q);
        }).toList();

        var users = widget.ticketsViewModel.allStudentAndSocialServiceUsers;
        if (_roleFilter != null) {
          users = users.where((u) => u.role == _roleFilter).toList();
        }

        UserModel? selectedUser;
        if (users.isNotEmpty) {
          selectedUser = users.firstWhere(
            (u) => u.id == _selectedUserId,
            orElse: () => users.first,
          );
        }
        final activeRoleChoice = _stagedRole ?? selectedUser?.role;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          children: <Widget>[
            PocketScreenHeader(
              title: 'Usuarios y roles',
              subtitle: 'Administra los permisos de la comunidad.',
              onBack: widget.onBack,
            ),

            // Barra de búsqueda correspondiente al Frame 10 · Usuarios y roles.
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  widget.ticketsViewModel.setStudentNameSearchQuery(val);
                  setState(() {});
                },
                decoration: InputDecoration(
                  hintText: 'Nombre, boleta o correo',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(14),
                    child: PocketPngIcon(
                      assetPath: 'assets/icons/search.png',
                      fallbackIcon: Icons.search_rounded,
                      size: 22,
                    ),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            widget.ticketsViewModel
                                .setStudentNameSearchQuery('');
                            setState(() {});
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Píldoras de filtrado por rol de usuario.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                PocketFilterPill(
                  label: 'Todos',
                  selected: _roleFilter == null,
                  onTap: () => setState(() => _roleFilter = null),
                ),
                PocketFilterPill(
                  label: 'Alumnos ESCOM',
                  selected: _roleFilter == UserRole.alumno,
                  onTap: () => setState(
                    () => _roleFilter =
                        _roleFilter == UserRole.alumno ? null : UserRole.alumno,
                  ),
                ),
                PocketFilterPill(
                  label: 'Servicio social',
                  selected: _roleFilter == UserRole.servicioSocial,
                  onTap: () => setState(
                    () => _roleFilter = _roleFilter == UserRole.servicioSocial
                        ? null
                        : UserRole.servicioSocial,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Solicitudes pendientes de Trabajadores UDI que ya completaron la verificación de correo.
            if (pendingWorkers.isNotEmpty) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF111C44) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: EscomTheme.escomCyan.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Aprobación de Trabajadores UDI (${pendingWorkers.length})',
                            style: TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color:
                                  isDark ? Colors.white : EscomTheme.escomBlue,
                            ),
                          ),
                        ),
                        const PocketPillBadge(
                          label: 'Correo verificado',
                          backgroundColor: EscomTheme.successBg,
                          textColor: EscomTheme.successGreen,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Estos trabajadores ya verificaron su correo electrónico y esperan tu autorización para iniciar sesión.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        color: EscomTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...pendingWorkers.map((worker) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF182657)
                              : EscomTheme.canvasGray,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              worker.fullName,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : EscomTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${worker.identifier} · ${worker.email}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: EscomTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: ElevatedButton(
                                      onPressed: () => widget.ticketsViewModel
                                          .approveWorkerRegistration(worker.id),
                                      child: const Text(
                                        'Aprobar acceso',
                                        style: TextStyle(fontSize: 14.5),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  height: 44,
                                  child: TextButton(
                                    onPressed: () => widget.ticketsViewModel
                                        .rejectWorkerRegistration(worker),
                                    style: TextButton.styleFrom(
                                      backgroundColor:
                                          EscomTheme.highPriorityBg,
                                      foregroundColor:
                                          EscomTheme.outageAlertRed,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Rechazar',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            if (users.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF111C44) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'No se encontraron usuarios con ese criterio.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: EscomTheme.textSecondary,
                  ),
                ),
              )
            else ...<Widget>[
              // Tarjeta editora de rol para el usuario seleccionado (Frame 10 · Usuarios y roles).
              if (selectedUser != null) ...<Widget>[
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
                        'Cambiar tipo de usuario',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : EscomTheme.escomBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        selectedUser.fullName,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : EscomTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${selectedUser.identifier} · ${selectedUser.email}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Tipo de usuario',
                        style: TextStyle(
                          fontSize: 15,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: <Widget>[
                          _RoleChoicePill(
                            label: 'Comunidad ESCOM',
                            selected: activeRoleChoice == UserRole.alumno,
                            onTap: () {
                              setState(() => _stagedRole = UserRole.alumno);
                            },
                          ),
                          _RoleChoicePill(
                            label: 'Servicio social',
                            selected:
                                activeRoleChoice == UserRole.servicioSocial,
                            onTap: () {
                              setState(
                                () => _stagedRole = UserRole.servicioSocial,
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        activeRoleChoice == UserRole.servicioSocial
                            ? 'El nuevo rol permite atender tickets y consultar horas de servicio.'
                            : 'El rol de Comunidad ESCOM permite levantar y dar seguimiento a reportes.',
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: activeRoleChoice == null
                      ? null
                      : () async {
                          final target = selectedUser!;
                          // Si no se seleccionó otro rol en las píldoras, alterna automáticamente al rol contrario.
                          final chosenRole = activeRoleChoice == target.role
                              ? (target.role == UserRole.servicioSocial
                                  ? UserRole.alumno
                                  : UserRole.servicioSocial)
                              : activeRoleChoice;
                          await widget.ticketsViewModel.changeStudentRole(
                            targetUserId: target.id,
                            newRole: chosenRole,
                          );
                          if (mounted) {
                            setState(() => _stagedRole = null);
                          }
                        },
                  child: Text(
                    activeRoleChoice != null &&
                            activeRoleChoice != selectedUser.role
                        ? 'Guardar cambio de rol'
                        : (selectedUser.role == UserRole.servicioSocial
                            ? 'Cambiar a Comunidad ESCOM'
                            : 'Cambiar a Servicio social'),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Solo la jefatura puede modificar estos permisos.',
                  style: TextStyle(
                    fontSize: 14,
                    color: EscomTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
              ],

              Text(
                'Comunidad registrada (${users.length})',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : EscomTheme.escomBlue,
                ),
              ),
              const SizedBox(height: 12),

              // Listado completo de tarjetas de usuarios filtrados.
              ...users.map((u) {
                final isChosen = selectedUser?.id == u.id;
                final isSocialService = u.role == UserRole.servicioSocial;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: isDark ? const Color(0xFF111C44) : Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () {
                        setState(() {
                          _selectedUserId = u.id;
                          _stagedRole = u.role;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          border: isChosen
                              ? Border.all(
                                  color: EscomTheme.escomCyan,
                                  width: 2,
                                )
                              : null,
                        ),
                        child: Row(
                          children: <Widget>[
                            PocketPngIcon(
                              assetPath: 'assets/icons/user_navy.png',
                              fallbackIcon: Icons.person_outline_rounded,
                              size: 24,
                              color: isDark ? Colors.white : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    u.fullName,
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
                                    '${u.identifier} · ${isSocialService ? "Servicio social" : "Comunidad ESCOM"}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: EscomTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PocketPillBadge(
                              label: isChosen
                                  ? 'Elegido'
                                  : (isSocialService ? 'S. Social' : 'Alumno'),
                              backgroundColor: isChosen
                                  ? EscomTheme.softBlue
                                  : (isSocialService
                                      ? EscomTheme.successBg
                                      : EscomTheme.canvasGray),
                              textColor: isChosen
                                  ? EscomTheme.escomCyan
                                  : (isSocialService
                                      ? EscomTheme.successGreen
                                      : EscomTheme.textSecondary),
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
}

// Píldora seleccionable para elegir el nuevo rol asignado al usuario.
class _RoleChoicePill extends StatelessWidget {
  const _RoleChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? EscomTheme.softBlue : EscomTheme.canvasGray,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(color: EscomTheme.escomCyan, width: 1.4)
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: selected
                  ? EscomTheme.escomCyan
                  : EscomTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
