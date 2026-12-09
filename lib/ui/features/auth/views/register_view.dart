import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/user_model.dart';
import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../view_models/auth_view_model.dart';

/// Flujo de registro y verificación de correo diseñado con el lenguaje visual de Pocket UDI en Figma:
/// 1. Envío del formulario (`Alumno ESCOM` o `Trabajador UDI`; `Jefe de la UDI` no tiene registro público).
/// 2. Validación del código de verificación de 6 dígitos enviado por correo.
/// 3. Acceso inmediato para `Alumno ESCOM`, o estado pendiente de aprobación del Jefe UDI para `Trabajador UDI`.
class RegisterView extends StatefulWidget {
  /// Crea una vista [RegisterView], opcionalmente iniciando directo en la verificación de [initialVerificationEmail].
  const RegisterView({
    super.key,
    required this.authViewModel,
    this.initialVerificationEmail,
  });

  final AuthViewModel authViewModel;
  final String? initialVerificationEmail;

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

/// Etapas del flujo de alta y verificación de cuenta.
enum _RegisterStep {
  form,
  verifyCode,
  pendingJefeApproval,
}

class _RegisterViewState extends State<RegisterView> {
  // Roles disponibles para registro público (el Jefe UDI se gestiona internamente).
  static const List<UserRole> _registrableRoles = <UserRole>[
    UserRole.alumno,
    UserRole.trabajadorUdi,
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  UserRole _selectedRole = UserRole.alumno;
  late _RegisterStep _step;
  String _verificationEmail = '';
  bool _requiresJefeApproval = false;

  @override
  void initState() {
    super.initState();
    // Si se recibió un correo pendiente desde LoginView, abre directamente el paso de verificación.
    final initialEmail = widget.initialVerificationEmail?.trim() ?? '';
    if (initialEmail.isNotEmpty) {
      _verificationEmail = initialEmail;
      _emailController.text = initialEmail;
      _step = _RegisterStep.verifyCode;
    } else {
      _step = _RegisterStep.form;
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  /// Valida y envía los datos del registro para disparar el código de verificación por correo.
  Future<void> _submitRegisterForm() async {
    if (!_formKey.currentState!.validate()) return;
    final result = await widget.authViewModel.requestRegistration(
      identifier: _identifierController.text.trim(),
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      role: _selectedRole,
      phone: _phoneController.text.trim(),
    );
    if (result.sent && mounted) {
      setState(() {
        _verificationEmail = result.email ?? _emailController.text.trim();
        _requiresJefeApproval = result.requiresJefeApproval;
        _codeController.clear();
        _step = _RegisterStep.verifyCode;
      });
    }
  }

  /// Valida el código de 6 dígitos; da acceso inmediato al alumno o pasa a espera de aprobación si es trabajador.
  Future<void> _submitVerificationCode() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa el código de verificación de 6 dígitos.'),
        ),
      );
      return;
    }

    final result = await widget.authViewModel.verifyEmailCode(
      email: _verificationEmail,
      code: code,
    );

    if (!mounted || !result.verified) return;

    if (result.pendingApproval) {
      setState(() {
        _step = _RegisterStep.pendingJefeApproval;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _resendCode() async {
    await widget.authViewModel.resendVerificationCode(_verificationEmail);
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 14),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: EscomTheme.textPrimary,
        ),
      ),
    );
  }

  Widget _buildFeedbackBanners() {
    final error = widget.authViewModel.errorMessage;
    final info = widget.authViewModel.infoMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (error != null)
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EscomTheme.highPriorityBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              error,
              style: const TextStyle(
                color: EscomTheme.outageAlertRed,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (info != null)
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EscomTheme.softBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              info,
              style: const TextStyle(
                color: EscomTheme.escomBlue,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  /// Construye el paso 1: formulario de captura de datos según el rol elegido.
  Widget _buildFormStep() {
    final isWorker = _selectedRole == UserRole.trabajadorUdi;
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PocketScreenHeader(
            title: 'Crear cuenta',
            subtitle: 'Regístrate y verifica tu correo electrónico.',
            onBack: () {
              widget.authViewModel.clearMessages();
              Navigator.of(context).pop();
            },
            trailing: const PocketMascotImage(width: 54, height: 64),
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: PocketPillBadge(
              label: 'Verificación por correo · ESCOM IPN',
              backgroundColor: EscomTheme.softBlue,
              textColor: EscomTheme.escomBlue,
            ),
          ),
          _buildFeedbackBanners(),
          _fieldLabel('Tipo de usuario'),
          DropdownButtonFormField<UserRole>(
            initialValue: _selectedRole,
            isExpanded: true,
            items: _registrableRoles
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
          if (isWorker)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EscomTheme.softBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Nota: Después de verificar tu correo electrónico, tu cuenta de Trabajador UDI deberá ser aprobada por el Jefe de la UDI para poder iniciar sesión.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: EscomTheme.escomBlue,
                ),
              ),
            ),
          _fieldLabel(
            isWorker ? 'Número de empleado UDI' : 'Número de boleta',
          ),
          TextFormField(
            controller: _identifierController,
            decoration: InputDecoration(
              hintText: isWorker ? 'Ej. EMP-UDI-105' : 'Ej. 2023630148',
            ),
            validator: (val) {
              if (val == null || val.trim().length < 5) {
                return 'Ingresa una boleta o número de empleado válido.';
              }
              return null;
            },
          ),
          _fieldLabel('Nombre completo'),
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              hintText: 'Andrea Martínez',
            ),
            validator: (val) {
              if (val == null || val.trim().length < 4) {
                return 'Ingresa tu nombre completo.';
              }
              return null;
            },
          ),
          _fieldLabel('Correo electrónico'),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText:
                  isWorker ? 'nombre.udi@escom.ipn.mx' : 'nombre@alumno.ipn.mx',
            ),
            validator: (val) {
              if (val == null || !val.contains('@') || !val.contains('.')) {
                return 'Ingresa un correo electrónico válido.';
              }
              return null;
            },
          ),
          _fieldLabel('Teléfono o extensión (opcional)'),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              hintText: '55 1234 5678',
            ),
          ),
          _fieldLabel('Contraseña (mínimo 8 caracteres)'),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              hintText: '••••••••••••',
            ),
            validator: (val) {
              if (val == null || val.length < 8) {
                return 'Usa al menos 8 caracteres.';
              }
              return null;
            },
          ),
          _fieldLabel('Confirmar contraseña'),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: const InputDecoration(
              hintText: 'Repite tu contraseña',
            ),
            validator: (val) {
              if (val == null || val.isEmpty) {
                return 'Confirma tu contraseña.';
              }
              if (val != _passwordController.text) {
                return 'Las contraseñas no coinciden.';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed:
                widget.authViewModel.isLoading ? null : _submitRegisterForm,
            child: widget.authViewModel.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.3,
                      color: Colors.white,
                    ),
                  )
                : const Text('Enviar código de verificación'),
          ),
        ],
      ),
    );
  }

  /// Construye el paso 2: captura del código de 6 dígitos enviado por correo electrónico.
  Widget _buildVerifyCodeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PocketScreenHeader(
          title: 'Verificar correo',
          subtitle:
              'Ingresa el código de 6 dígitos enviado a $_verificationEmail.',
          onBack: () {
            widget.authViewModel.clearMessages();
            if (widget.initialVerificationEmail != null) {
              Navigator.of(context).pop();
            } else {
              setState(() => _step = _RegisterStep.form);
            }
          },
          trailing: const PocketMascotImage(width: 54, height: 64),
        ),
        _buildFeedbackBanners(),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'Código de verificación',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: EscomTheme.escomBlue,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                  color: EscomTheme.escomBlue,
                ),
                decoration: const InputDecoration(
                  hintText: '000000',
                  counterText: '',
                ),
              ),
              if (_requiresJefeApproval) ...<Widget>[
                const SizedBox(height: 12),
                const Text(
                  'Al confirmar tu código, tu solicitud como Trabajador UDI se enviará automáticamente al Jefe de la UDI para su aprobación.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: EscomTheme.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed:
              widget.authViewModel.isLoading ? null : _submitVerificationCode,
          child: widget.authViewModel.isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: Colors.white,
                  ),
                )
              : const Text('Verificar y completar registro'),
        ),
        const SizedBox(height: 12),
        PocketSoftBlueButton(
          label: 'Reenviar código al correo',
          icon: Icons.mark_email_read_outlined,
          onPressed: widget.authViewModel.isLoading ? null : _resendCode,
        ),
      ],
    );
  }

  /// Construye el paso 3: confirmación de correo verificado en espera de aprobación del Jefe UDI.
  Widget _buildPendingApprovalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PocketScreenHeader(
          title: 'Correo verificado',
          subtitle: 'Solicitud enviada a la Jefatura de la UDI.',
          onBack: () {
            widget.authViewModel.clearMessages();
            Navigator.of(context).pop();
          },
          trailing: const PocketMascotImage(width: 58, height: 70),
        ),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PocketPillBadge(
                label: 'Pendiente de aprobación',
                backgroundColor: EscomTheme.warningBg,
                textColor: EscomTheme.warningAmber,
              ),
              SizedBox(height: 14),
              Text(
                'Tu correo electrónico ha sido confirmado.',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: EscomTheme.escomBlue,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Tu solicitud de registro como Trabajador de la UDI ya fue enviada al Jefe de la UDI para su revisión. Recibirás una notificación por correo en cuanto tu acceso sea aprobado.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: EscomTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        ElevatedButton(
          onPressed: () {
            widget.authViewModel.clearMessages();
            Navigator.of(context).pop();
          },
          child: const Text('Volver al inicio de sesión'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListenableBuilder(
                listenable: widget.authViewModel,
                builder: (context, _) {
                  switch (_step) {
                    case _RegisterStep.form:
                      return _buildFormStep();
                    case _RegisterStep.verifyCode:
                      return _buildVerifyCodeStep();
                    case _RegisterStep.pendingJefeApproval:
                      return _buildPendingApprovalStep();
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
