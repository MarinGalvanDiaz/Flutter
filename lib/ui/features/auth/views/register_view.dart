import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../view_models/auth_view_model.dart';

/// Registration view with real-time validation and BCrypt password hashing (RF1).
class RegisterView extends StatefulWidget {
  /// Creates a [RegisterView].
  const RegisterView({
    super.key,
    required this.authViewModel,
  });

  final AuthViewModel authViewModel;

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  UserRole _selectedRole = UserRole.alumno;

  @override
  void dispose() {
    _identifierController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitRegister() async {
    if (!_formKey.currentState!.validate()) return;
    final success = await widget.authViewModel.register(
      identifier: _identifierController.text.trim(),
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      role: _selectedRole,
      phone: _phoneController.text.trim(),
    );
    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registro de Usuario • UDI ESCOM'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'Alta en Sistema de Incidencias ESCOM',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tu contraseña se almacenará cifrada con algoritmo BCrypt (cost 12).',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<UserRole>(
                          initialValue: _selectedRole,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de Usuario en la ESCOM',
                            prefixIcon: Icon(Icons.assignment_ind_outlined),
                          ),
                          items: UserRole.values
                              .map(
                                (role) => DropdownMenuItem<UserRole>(
                                  value: role,
                                  child: Text(
                                    role.displayName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (role) {
                            if (role != null) {
                              setState(() => _selectedRole = role);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _identifierController,
                          decoration: InputDecoration(
                            labelText: _selectedRole == UserRole.alumno ||
                                    _selectedRole == UserRole.servicioSocial
                                ? 'Número de Boleta (10 dígitos)'
                                : 'Número de Empleado UDI',
                            prefixIcon: const Icon(Icons.numbers_rounded),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().length < 5) {
                              return 'Ingresa una boleta o número de empleado válido.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Nombre Completo',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().length < 4) {
                              return 'Ingresa tu nombre completo.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Correo Electrónico Institucional',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                          ),
                          validator: (val) {
                            if (val == null ||
                                !val.contains('@') ||
                                !val.contains('.')) {
                              return 'Ingresa un correo electrónico válido.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono o Extensión (Opcional)',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Contraseña Segura (Mínimo 8 caracteres)',
                            prefixIcon: Icon(Icons.lock_outline_rounded),
                          ),
                          validator: (val) {
                            if (val == null || val.length < 8) {
                              return 'Por seguridad BCrypt, usa al menos 8 caracteres.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText:
                                'Confirmar Contraseña (Escribir por 2da vez)',
                            prefixIcon: Icon(Icons.lock_reset_rounded),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Escribe nuevamente tu contraseña para confirmar.';
                            }
                            if (val != _passwordController.text) {
                              return 'Las contraseñas no coinciden. Verifica ambos campos.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        ListenableBuilder(
                          listenable: widget.authViewModel,
                          builder: (context, _) {
                            return ElevatedButton.icon(
                              onPressed: widget.authViewModel.isLoading
                                  ? null
                                  : _submitRegister,
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Registrar y Entrar'),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
