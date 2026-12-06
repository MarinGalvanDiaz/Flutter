import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Dedicated menu for the Jefe de la UDI to search ESCOM students and Social
/// Service students by name (or boleta/email) and manage their role
/// (`Alumno ESCOM` ↔ `Servicio Social UDI`).
class JefeStudentsMenuView extends StatefulWidget {
  /// Creates a [JefeStudentsMenuView].
  const JefeStudentsMenuView({
    super.key,
    required this.currentUser,
    required this.ticketsViewModel,
  });

  final UserModel currentUser;
  final TicketsViewModel ticketsViewModel;

  @override
  State<JefeStudentsMenuView> createState() => _JefeStudentsMenuViewState();
}

class _JefeStudentsMenuViewState extends State<JefeStudentsMenuView> {
  final TextEditingController _searchController = TextEditingController();
  UserRole? _roleFilter;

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
    return ListenableBuilder(
      listenable: widget.ticketsViewModel,
      builder: (context, _) {
        var users = widget.ticketsViewModel.allStudentAndSocialServiceUsers;
        if (_roleFilter != null) {
          users = users.where((u) => u.role == _roleFilter).toList();
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Directorio de Alumnos y Servicio Social',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Busca alumnos o prestadores de servicio social por nombre, boleta o correo y gestiona su rol en la UDI.',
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
                        hintText: 'Buscar alumno por nombre o boleta...',
                        prefixIcon: const Icon(Icons.person_search_rounded),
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
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilterChip(
                          label: const Text('Todos'),
                          selected: _roleFilter == null,
                          onSelected: (_) {
                            setState(() => _roleFilter = null);
                          },
                        ),
                        FilterChip(
                          label: const Text('Servicio Social UDI'),
                          selected: _roleFilter == UserRole.servicioSocial,
                          onSelected: (sel) {
                            setState(
                              () => _roleFilter =
                                  sel ? UserRole.servicioSocial : null,
                            );
                          },
                        ),
                        FilterChip(
                          label: const Text('Alumnos ESCOM'),
                          selected: _roleFilter == UserRole.alumno,
                          onSelected: (sel) {
                            setState(
                              () => _roleFilter = sel ? UserRole.alumno : null,
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (users.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No se encontraron alumnos con ese nombre.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              )
            else
              ...users.map((u) {
                final isSocialService = u.role == UserRole.servicioSocial;
                final nextRole = isSocialService
                    ? UserRole.alumno
                    : UserRole.servicioSocial;
                final badgeColor = isSocialService
                    ? const Color(0xFF0D9488)
                    : EscomTheme.escomCyan;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: badgeColor.withValues(alpha: 0.15),
                      child: Icon(
                        isSocialService
                            ? Icons.school_rounded
                            : Icons.person_outline_rounded,
                        color: badgeColor,
                      ),
                    ),
                    title: Text(
                      u.fullName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'Boleta: ${u.identifier}\n${u.email} • ${u.role.displayName}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: true,
                    trailing: FilledButton.tonal(
                      onPressed: () {
                        widget.ticketsViewModel.changeStudentRole(
                          targetUserId: u.id,
                          newRole: nextRole,
                        );
                      },
                      child: Text(
                        isSocialService ? 'Pasar a Alumno' : 'Pasar a S. Social',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
