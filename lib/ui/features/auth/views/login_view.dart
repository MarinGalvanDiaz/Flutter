import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../view_models/auth_view_model.dart';
import 'forgot_password_view.dart';
import 'register_view.dart';

/// Institutional login screen for UDI ESCOM with real-time form validation,
/// BCrypt authentication, and quick role selectors for live academic evaluation.
class LoginView extends StatefulWidget {
  /// Creates a [LoginView].
  const LoginView({
    super.key,
    required this.authViewModel,
  });

  final AuthViewModel authViewModel;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController =
      TextEditingController(text: 'aramirez2405@alumno.ipn.mx');
  final TextEditingController _passwordController =
      TextEditingController(text: 'EscomUdi2027!');
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    await widget.authViewModel.login(
      emailOrIdentifier: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }

  Future<void> _quickDemoLogin(String email) async {
    _emailController.text = email;
    _passwordController.text = 'EscomUdi2027!';
    await widget.authViewModel.login(
      emailOrIdentifier: email,
      password: 'EscomUdi2027!',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: ListenableBuilder(
                    listenable: widget.authViewModel,
                    builder: (context, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Institutional Header Card
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: <Color>[
                                  EscomTheme.escomBlue,
                                  Color(0xFF0F4C81),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: EscomTheme.escomBlue.withValues(alpha: 0.25),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Column(
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.dns_rounded,
                                    size: 36,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'UNIDAD DE INFORMÁTICA • ESCOM',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Sistema de Gestión de Incidencias',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 21,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Instituto Politécnico Nacional • Seguridad BCrypt + JWT',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Error Banner
                          if (widget.authViewModel.errorMessage != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: EscomTheme.outageAlertRed.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: EscomTheme.outageAlertRed.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: EscomTheme.outageAlertRed,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      widget.authViewModel.errorMessage!,
                                      style: const TextStyle(
                                        color: EscomTheme.outageAlertRed,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Login Form Card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Form(
                                key: _formKey,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    const Text(
                                      'Iniciar Sesión Segura',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextFormField(
                                      controller: _emailController,
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Correo Institucional o Boleta / No. Empleado',
                                        prefixIcon: Icon(
                                          Icons.badge_outlined,
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Ingresa tu correo institucional o boleta.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _passwordController,
                                      obscureText: _obscurePassword,
                                      decoration: InputDecoration(
                                        labelText: 'Contraseña',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                        ),
                                        suffixIcon: IconButton(
                                          onPressed: () {
                                            setState(() {
                                              _obscurePassword =
                                                  !_obscurePassword;
                                            });
                                          },
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.length < 6) {
                                          return 'La contraseña debe tener al menos 6 caracteres.';
                                        }
                                        return null;
                                      },
                                    ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  ForgotPasswordView(
                                                authViewModel:
                                                    widget.authViewModel,
                                              ),
                                            ),
                                          );
                                        },
                                        child: const Text(
                                          '¿Olvidaste tu contraseña?',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ElevatedButton.icon(
                                      onPressed: widget.authViewModel.isLoading
                                          ? null
                                          : _submitLogin,
                                      icon: widget.authViewModel.isLoading
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(Icons.login_rounded),
                                      label: const Text('Ingresar a UDI ESCOM'),
                                    ),
                                    const SizedBox(height: 10),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => RegisterView(
                                              authViewModel:
                                                  widget.authViewModel,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                      ),
                                      label: const Text(
                                        'Crear Cuenta Institucional',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Quick Role Switcher for Academic Evaluation (4 Roles)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.verified_user_outlined,
                                        size: 18,
                                        color: EscomTheme.escomBlue,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Acceso Rápido por Rol (Cuentas Semilla con BCrypt)',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Selecciona un perfil para evaluar su vista y permisos en tiempo real:',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      _DemoRoleChip(
                                        label: '1. Jefe de la UDI',
                                        subtitle: 'Ver todo • Auto-asignar • Falla Red',
                                        role: UserRole.jefeUdi,
                                        onTap: () => _quickDemoLogin(
                                          'jefe.udi@escom.ipn.mx',
                                        ),
                                      ),
                                      _DemoRoleChip(
                                        label: '2. Trabajador UDI',
                                        subtitle: 'Ver asignados • Delegar S.S. • Cerrar',
                                        role: UserRole.trabajadorUdi,
                                        onTap: () => _quickDemoLogin(
                                          'carlos.udi@escom.ipn.mx',
                                        ),
                                      ),
                                      _DemoRoleChip(
                                        label: '3. Servicio Social',
                                        subtitle: 'Ver asignados • Cerrar con foto',
                                        role: UserRole.servicioSocial,
                                        onTap: () => _quickDemoLogin(
                                          'dhernandez2201@alumno.ipn.mx',
                                        ),
                                      ),
                                      _DemoRoleChip(
                                        label: '4. Alumno ESCOM',
                                        subtitle: 'Reportar Equipo/Correo • Offline SQLite',
                                        role: UserRole.alumno,
                                        onTap: () => _quickDemoLogin(
                                          'aramirez2405@alumno.ipn.mx',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoRoleChip extends StatelessWidget {
  const _DemoRoleChip({
    required this.label,
    required this.subtitle,
    required this.role,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final UserRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = EscomTheme.colorForRole(role);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 195,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10.5,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
