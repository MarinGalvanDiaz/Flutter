import 'package:material_ui/material_ui.dart';

import '../../../../config/app_env.dart';
import '../../../core/theme/escom_theme.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../dashboard/view_models/tickets_view_model.dart';

/// Implements RF1 Profile Management: View and edit personal data, avatar,
/// account preferences (Light/Dark theme), BCrypt password update, Mailtrap
/// audit log inspection, and secure JWT logout.
class ProfileView extends StatefulWidget {
  /// Creates a [ProfileView].
  const ProfileView({
    super.key,
    required this.authViewModel,
    required this.ticketsViewModel,
  });

  final AuthViewModel authViewModel;
  final TicketsViewModel ticketsViewModel;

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
              'Si deseas cambiar tu contraseña, debe tener mínimo 8 caracteres.',
            ),
          ),
        );
        return;
      }
      if (newPass != confirmPass) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Las dos contraseñas no coinciden. Debes escribirla igual 2 veces.',
            ),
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
          title: const Text('Eliminar Perfil / Cuenta'),
          content: const Text(
            '¿Estás seguro de que deseas eliminar permanentemente tu perfil del sistema de la UDI ESCOM? Esta acción no se puede deshacer.',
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
              child: const Text('Sí, Eliminar mi Perfil'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.authViewModel.deleteAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authViewModel.currentUser;
    if (user == null) return const SizedBox.shrink();

    final roleColor = EscomTheme.colorForRole(user.role);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // User Identity Banner
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: roleColor.withValues(alpha: 0.15),
                        child: Text(
                          user.fullName.isNotEmpty
                              ? user.fullName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: roleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: roleColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                user.role.displayName,
                                style: TextStyle(
                                  color: roleColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user.fullName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${user.email} • ID: ${user.identifier}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Edit Profile & BCrypt Password Form
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Gestión de Perfil y Seguridad (RF1)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nombre Completo',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono / Extensión UDI',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newPasswordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText:
                              'Nueva Contraseña (Opcional • Se cifrará con BCrypt)',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmNewPasswordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText:
                              'Confirmar Nueva Contraseña (Escribir por 2da vez)',
                          prefixIcon: Icon(Icons.verified_user_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Modo Oscuro (Preferencia de Cuenta)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        value:
                            widget.authViewModel.themeMode == ThemeMode.dark,
                        onChanged: (_) =>
                            widget.authViewModel.toggleThemeMode(),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _saveProfile,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Actualizar Datos del Perfil'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Environment & Mailtrap Audit Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Row(
                        children: <Widget>[
                          Icon(
                            Icons.security_rounded,
                            color: EscomTheme.escomBlue,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Configuración de Entorno (../.env) y Bitácora Mailtrap',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '• Servidor PostgreSQL API: ${AppEnv.apiBaseUrl}\n'
                        '• Host SMTP Mailtrap: ${_liveBackendEnv?['mailtrapHost'] ?? AppEnv.mailtrapHost}:${_liveBackendEnv?['mailtrapPort'] ?? 2525}\n'
                        '• Estado Mailtrap en Backend: ${_liveBackendEnv?['mailtrapMode'] ?? 'Consultando backend...'}\n'
                        '• Usuario Mailtrap cargado: ${_liveBackendEnv?['mailtrapUserPreview'] ?? 'N/D'}\n'
                        '• Remitente Institucional: ${_liveBackendEnv?['mailtrapFromEmail'] ?? AppEnv.mailtrapFromEmail}\n'
                        '• Correo Jefe UDI: ${_liveBackendEnv?['jefeUdiEmail'] ?? AppEnv.jefeUdiEmail}\n'
                        '• Factor de Costo BCrypt: ${AppEnv.bcryptCost} rondas logarítmicas',
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed:
                            _checkingEnv ? null : _refreshBackendEnvStatus,
                        icon: _checkingEnv
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: const Text(
                          'Verificar / Recargar ../.env desde el Backend',
                        ),
                      ),
                      if (widget.ticketsViewModel.mailtrapLogs
                          .isNotEmpty) ...<Widget>[
                        const Divider(height: 22),
                        const Text(
                          'Últimos Correos Enviados vía Mailtrap:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...widget.ticketsViewModel.mailtrapLogs
                            .take(4)
                            .map((log) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  log.subject,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Destinatarios: ${log.recipients.join(", ")}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Secure Logout Button
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: EscomTheme.outageAlertRed,
                  side: const BorderSide(color: EscomTheme.outageAlertRed),
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: widget.authViewModel.logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Cerrar Sesión Segura (Eliminar Token JWT)'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: EscomTheme.outageAlertRed,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: _confirmDeleteProfile,
                icon: const Icon(Icons.person_remove_alt_1_rounded),
                label: const Text('Eliminar mi Perfil Permanentemente'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
