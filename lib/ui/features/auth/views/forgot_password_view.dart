import 'package:material_ui/material_ui.dart';

import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../view_models/auth_view_model.dart';

/// Pantalla de recuperación de contraseña en 2 pasos con el estilo de formularios de Pocket UDI en Figma (RF1):
/// 1. Solicitar un código de recuperación de 6 dígitos por correo institucional.
/// 2. Ingresar el código de 6 dígitos y definir una nueva contraseña con hash BCrypt.
class ForgotPasswordView extends StatefulWidget {
  /// Crea una vista [ForgotPasswordView].
  const ForgotPasswordView({
    super.key,
    required this.authViewModel,
  });

  final AuthViewModel authViewModel;

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

/// Etapas del flujo de recuperación de contraseña.
enum _ForgotStep {
  requestCode,
  resetPassword,
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  _ForgotStep _step = _ForgotStep.requestCode;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Valida el correo ingresado y solicita el envío del código temporal de recuperación.
  Future<void> _sendReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa un correo institucional válido.'),
        ),
      );
      return;
    }
    final sent = await widget.authViewModel.sendPasswordReset(email);
    if (sent && mounted) {
      setState(() {
        _step = _ForgotStep.resetPassword;
      });
    }
  }

  /// Valida el código de 6 dígitos y la nueva contraseña antes de confirmar el restablecimiento.
  Future<void> _confirmReset() async {
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;

    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa el código de 6 dígitos enviado a tu correo.'),
        ),
      );
      return;
    }
    if (newPass.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La nueva contraseña debe tener mínimo 8 caracteres.'),
        ),
      );
      return;
    }
    if (newPass != confirmPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Las contraseñas no coinciden.'),
        ),
      );
      return;
    }

    final ok = await widget.authViewModel.confirmPasswordReset(
      email: email,
      code: code,
      newPassword: newPass,
    );

    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contraseña actualizada correctamente. Ya puedes iniciar sesión.',
          ),
          backgroundColor: EscomTheme.escomBlue,
        ),
      );
      widget.authViewModel.clearMessages();
      Navigator.of(context).pop();
    }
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

  /// Renderiza los banners de error o confirmación devueltos por [AuthViewModel].
  Widget _buildFeedbackBanners() {
    final error = widget.authViewModel.errorMessage;
    final info = widget.authViewModel.infoMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (error != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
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
            margin: const EdgeInsets.only(top: 12),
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

  /// Construye el paso 1: solicitud de código de recuperación por correo institucional.
  Widget _buildRequestStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PocketScreenHeader(
          title: 'Recuperar acceso',
          subtitle:
              'Te enviaremos un código temporal de 6 dígitos a tu correo.',
          onBack: () {
            widget.authViewModel.clearMessages();
            Navigator.of(context).pop();
          },
          trailing: const PocketMascotImage(width: 58, height: 70),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: PocketPillBadge(
            label: 'Notificación Mailtrap',
            backgroundColor: EscomTheme.softBlue,
            textColor: EscomTheme.escomBlue,
          ),
        ),
        _buildFeedbackBanners(),
        _fieldLabel('Correo institucional'),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'nombre@alumno.ipn.mx',
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: EscomTheme.softBlue,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Restablecimiento seguro',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: EscomTheme.escomBlue,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Usa el correo registrado en tu cuenta para recibir el código de recuperación (vigencia 15 minutos).',
                style: TextStyle(
                  fontSize: 14.5,
                  color: EscomTheme.escomBlue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: widget.authViewModel.isLoading ? null : _sendReset,
          child: widget.authViewModel.isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: Colors.white,
                  ),
                )
              : const Text('Enviar código de recuperación'),
        ),
        const SizedBox(height: 12),
        PocketSoftBlueButton(
          label: 'Ya tengo un código',
          icon: Icons.vpn_key_outlined,
          onPressed: () {
            if (_emailController.text.trim().isEmpty ||
                !_emailController.text.contains('@')) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Escribe primero el correo donde recibiste el código.',
                  ),
                ),
              );
              return;
            }
            widget.authViewModel.clearMessages();
            setState(() => _step = _ForgotStep.resetPassword);
          },
        ),
      ],
    );
  }

  /// Construye el paso 2: ingreso del código de 6 dígitos y captura de la nueva contraseña.
  Widget _buildResetStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PocketScreenHeader(
          title: 'Cambiar contraseña',
          subtitle:
              'Ingresa el código enviado a ${_emailController.text.trim()}.',
          onBack: () {
            widget.authViewModel.clearMessages();
            setState(() => _step = _ForgotStep.requestCode);
          },
          trailing: const PocketMascotImage(width: 58, height: 70),
        ),
        _buildFeedbackBanners(),
        _fieldLabel('Código de verificación (6 dígitos)'),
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
        _fieldLabel('Nueva contraseña (mínimo 8 caracteres)'),
        TextField(
          controller: _newPasswordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            hintText: '••••••••••••',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        _fieldLabel('Confirmar nueva contraseña'),
        TextField(
          controller: _confirmPasswordController,
          obscureText: _obscurePassword,
          decoration: const InputDecoration(
            hintText: 'Repite tu nueva contraseña',
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: widget.authViewModel.isLoading ? null : _confirmReset,
          child: widget.authViewModel.isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: Colors.white,
                  ),
                )
              : const Text('Actualizar contraseña'),
        ),
        const SizedBox(height: 12),
        PocketSoftBlueButton(
          label: 'Reenviar código al correo',
          icon: Icons.mark_email_read_outlined,
          onPressed: widget.authViewModel.isLoading ? null : _sendReset,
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
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListenableBuilder(
                listenable: widget.authViewModel,
                builder: (context, _) {
                  return _step == _ForgotStep.requestCode
                      ? _buildRequestStep()
                      : _buildResetStep();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
