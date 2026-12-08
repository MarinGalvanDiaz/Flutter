import 'package:material_ui/material_ui.dart';

import '../../../../config/app_env.dart';
import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Pocket UDI Profile & Account screen matching Figma Frames `18 · Perfil y cuenta`
/// and `21 · Perfil · Jefatura`, while preserving RF1 profile/password updates,
/// dark mode preference, and `../.env` / Mailtrap audit diagnostics.
class ProfileView extends StatefulWidget {
  /// Creates a [ProfileView].
  const ProfileView({
    super.key,
    required this.authViewModel,
    required this.ticketsViewModel,
    this.onBack,
  });

  final AuthViewModel authViewModel;
  final TicketsViewModel ticketsViewModel;
  final VoidCallback? onBack;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmNewPasswordController =
      TextEditingController();
  Map<String, dynamic>? _liveBackendEnv;
  bool _checkingEnv = false;
  bool _showSecurityAndDiagnostics = false;

  @override
  void initState() {
    super.initState();
    final user = widget.authViewModel.currentUser;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _refreshBackendEnvStatus();
  }

  Future<void> _refreshBackendEnvStatus() async {
    setState(() => _checkingEnv = true);
    final envData = await widget
        .ticketsViewModel.ticketRepository.apiClient
        .fetchBackendEnvStatus();
    if (mounted) {
      setState(() {
        _liveBackendEnv = envData;
        _checkingEnv = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _newPasswordController.dispose();
    _confirmNewPasswordController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final newPass = _newPasswordController.text.trim();
    final confirmPass = _confirmNewPasswordController.text.trim();
    if (newPass.isNotEmpty || confirmPass.isNotEmpty) {
      if (newPass.length < 8) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La nueva contraseña debe tener mínimo 8 caracteres.',
            ),
          ),
        );
        return;
      }
      if (newPass != confirmPass) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Las dos contraseñas no coinciden.'),
          ),
        );
        return;
      }
    }

    final ok = await widget.authViewModel.updateProfile(
      fullName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      newPassword: newPass.isNotEmpty ? newPass : null,
    );

    if (ok && mounted) {
      _newPasswordController.clear();
      _confirmNewPasswordController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perfil y credenciales actualizados con éxito.'),
        ),
      );
    }
  }

  Future<void> _confirmDeleteProfile() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Eliminar mi cuenta'),
          content: const Text(
            '¿Estás seguro de que deseas eliminar permanentemente tu perfil de Pocket UDI ESCOM? Esta acción no se puede deshacer.',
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
              child: const Text('Eliminar cuenta'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.authViewModel.deleteAccount();
    }
  }

  Widget _fieldLabel(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : EscomTheme.textPrimary,
        ),
      ),
    );
  }

  Widget _readOnlyBox(String value) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111C44) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF24346B) : EscomTheme.fieldBorder,
        ),
      ),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 16,
          color: isDark ? EscomTheme.onNavyMuted : EscomTheme.textSecondary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authViewModel.currentUser;
    if (user == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isJefe = user.role == UserRole.jefeUdi;
    final idLine = (user.role == UserRole.alumno ||
            user.role == UserRole.servicioSocial)
        ? 'Boleta ${user.identifier}'
        : 'Personal de la UDI · ${user.identifier}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PocketScreenHeader(
                title: 'Mi perfil',
                subtitle: 'Administra tu información y tu cuenta.',
                onBack: widget.onBack,
              ),

              // Deep-navy identity card + Mascot matching Figma Frames 18 & 21
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: EscomTheme.escomBlue,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            user.fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            user.role.displayName,
                            style: const TextStyle(
                              color: EscomTheme.onNavyMuted,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            idLine,
                            style: const TextStyle(
                              color: EscomTheme.navInactive,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const PocketMascotImage(width: 78, height: 102),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              _fieldLabel('Correo institucional'),
              _readOnlyBox(user.email),
              const SizedBox(height: 16),

              _fieldLabel('Unidad académica'),
              _readOnlyBox('Escuela Superior de Cómputo'),
              const SizedBox(height: 18),

              // Expandable Security, Theme & Mailtrap/.env section
              Material(
                color: isDark ? const Color(0xFF111C44) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    setState(() {
                      _showSecurityAndDiagnostics =
                          !_showSecurityAndDiagnostics;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            isJefe
                                ? 'Preferencias y diagnóstico de entorno'
                                : 'Editar datos, contraseña y entorno',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  isDark ? Colors.white : EscomTheme.escomBlue,
                            ),
                          ),
                        ),
                        Icon(
                          _showSecurityAndDiagnostics
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: isDark ? Colors.white : EscomTheme.escomBlue,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (_showSecurityAndDiagnostics) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF111C44) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (isJefe) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: EscomTheme.softBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'La cuenta del Jefe de la UDI se administra exclusivamente de forma directa en la base de datos PostgreSQL.',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: EscomTheme.escomBlue,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ] else ...<Widget>[
                        _fieldLabel('Nombre completo'),
                        TextField(controller: _nameController),
                        const SizedBox(height: 12),
                        _fieldLabel('Teléfono / extensión'),
                        TextField(controller: _phoneController),
                        const SizedBox(height: 12),
                        _fieldLabel('Nueva contraseña (BCrypt)'),
                        TextField(
                          controller: _newPasswordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: 'Mínimo 8 caracteres',
                          ),
                        ),
                        const SizedBox(height: 12),
                        _fieldLabel('Confirmar nueva contraseña'),
                        TextField(
                          controller: _confirmNewPasswordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: 'Repite la nueva contraseña',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Modo oscuro',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                        value:
                            widget.authViewModel.themeMode == ThemeMode.dark,
                        onChanged: (_) =>
                            widget.authViewModel.toggleThemeMode(),
                      ),
                      if (!isJefe) ...<Widget>[
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: _saveProfile,
                          child: const Text('Guardar cambios de perfil'),
                        ),
                      ],
                      const Divider(height: 28),
                      Text(
                        'Estado del servidor: ${AppEnv.apiBaseUrl}\n'
                        'Mailtrap: ${_liveBackendEnv?['mailtrapMode'] ?? 'Verificando…'} (${_liveBackendEnv?['mailtrapHost'] ?? AppEnv.mailtrapHost})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      PocketSoftBlueButton(
                        label: _checkingEnv
                            ? 'Consultando backend…'
                            : 'Verificar entorno ../.env',
                        onPressed:
                            _checkingEnv ? null : _refreshBackendEnvStatus,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // "Cerrar sesión" soft-blue CTA matching Figma Frames 18 & 21
              PocketSoftBlueButton(
                label: 'Cerrar sesión',
                onPressed: widget.authViewModel.logout,
              ),
              const SizedBox(height: 20),

              // Bottom card: Jefatura permissions (Frame 21) or Delete account (Frame 18)
              if (isJefe)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF111C44) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Permisos de jefatura',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : EscomTheme.escomBlue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Gestión de tickets, asignaciones, usuarios e incidencias globales.',
                        style: TextStyle(
                          fontSize: 15.5,
                          height: 1.35,
                          color: EscomTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Material(
                  color: isDark ? const Color(0xFF111C44) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _confirmDeleteProfile,
                    child: const Padding(
                      padding: EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Eliminar mi cuenta',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: EscomTheme.outageAlertRed,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Puedes solicitar la eliminación de tu cuenta. Antes de continuar se pedirá confirmación.',
                            style: TextStyle(
                              fontSize: 15.5,
                              height: 1.35,
                              color: EscomTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
