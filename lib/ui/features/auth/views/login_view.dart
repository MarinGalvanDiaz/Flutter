import 'package:material_ui/material_ui.dart';

import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../view_models/auth_view_model.dart';
import 'forgot_password_view.dart';
import 'register_view.dart';

/// Pantalla de inicio de sesión de producción de Pocket UDI basada en el marco `01 · Acceso` de Figma:
/// - Lienzo completo azul marino profundo `#09184D`
/// - Etiqueta de acento `"UDI / ESCOM"` + encabezado principal `"Tu soporte,\nmás cerca."`
/// - Campos translúcidos tipo cristal para correo institucional y contraseña (vacíos por defecto)
/// - Botón principal azul eléctrico `#2563EB` `"Iniciar sesión"`
/// - Texto `"Soporte\npara tu\ncampus."` junto a la ilustración de la mascota robot UDI.
class LoginView extends StatefulWidget {
  /// Crea una vista [LoginView].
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
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Valida el formulario y ejecuta el inicio de sesión mediante [AuthViewModel].
  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    await widget.authViewModel.login(
      emailOrIdentifier: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }

  /// Construye el estilo translúcido tipo cristal para los campos de entrada sobre fondo oscuro.
  InputDecoration _glassDecoration({
    required String hintText,
    required Widget prefixIcon,
    Widget? suffixIcon,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: Colors.white.withValues(alpha: 0.25),
      ),
    );
    return InputDecoration(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.12),
      hintText: hintText,
      hintStyle: const TextStyle(
        color: EscomTheme.onNavyMuted,
        fontSize: 16,
      ),
      errorStyle: const TextStyle(
        color: Color(0xFFFFB4C0),
        fontSize: 12.5,
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFF74A6FF),
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF8A9B)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF8A9B), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EscomTheme.escomBlue,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListenableBuilder(
                listenable: widget.authViewModel,
                builder: (context, _) {
                  final pendingEmail =
                      widget.authViewModel.pendingVerificationEmail;
                  return Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'UDI / ESCOM',
                          style: TextStyle(
                            color: EscomTheme.onNavyTag,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Tu soporte,\nmás cerca.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            height: 1.28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Ingresa con tu cuenta institucional.',
                          style: TextStyle(
                            color: EscomTheme.onNavyMuted,
                            fontSize: 16,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Si el servidor requiere verificar el correo antes de entrar, ofrece acceso directo al paso de código.
                        if (widget.authViewModel.errorMessage != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0x33FF6B81),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0x88FF8A9B),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      color: Color(0xFFFFCDD5),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        widget.authViewModel.errorMessage!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (pendingEmail != null &&
                                    pendingEmail.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: () {
                                        widget.authViewModel.clearMessages();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => RegisterView(
                                              authViewModel:
                                                  widget.authViewModel,
                                              initialVerificationEmail:
                                                  pendingEmail,
                                            ),
                                          ),
                                        );
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: EscomTheme.onNavyTag,
                                      ),
                                      child: const Text(
                                        'Ingresar código de verificación',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                        const Text(
                          'Correo institucional',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                          cursorColor: Colors.white,
                          decoration: _glassDecoration(
                            hintText: 'nombre@alumno.ipn.mx',
                            prefixIcon: const Padding(
                              padding: EdgeInsets.all(15),
                              child: PocketPngIcon(
                                assetPath: 'assets/icons/mail.png',
                                fallbackIcon: Icons.mail_outline_rounded,
                                size: 22,
                                color: EscomTheme.onNavyMuted,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Ingresa tu correo o identificador.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        const Text(
                          'Contraseña',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                          cursorColor: Colors.white,
                          decoration: _glassDecoration(
                            hintText: '••••••••••••',
                            prefixIcon: const Padding(
                              padding: EdgeInsets.all(15),
                              child: PocketPngIcon(
                                assetPath: 'assets/icons/lock.png',
                                fallbackIcon: Icons.lock_outline_rounded,
                                size: 22,
                                color: EscomTheme.onNavyMuted,
                              ),
                            ),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: EscomTheme.onNavyMuted,
                                size: 20,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null) {
                              return 'La contraseña no debe estar vacía.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),

                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: <Widget>[
                            TextButton(
                              onPressed: () {
                                widget.authViewModel.clearMessages();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RegisterView(
                                      authViewModel: widget.authViewModel,
                                    ),
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: EscomTheme.onNavyTag,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                              ),
                              child: const Text(
                                'Crear cuenta',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                widget.authViewModel.clearMessages();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ForgotPasswordView(
                                      authViewModel: widget.authViewModel,
                                    ),
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFC5D5FF),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                              ),
                              child: const Text(
                                'Olvidé mi contraseña',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: widget.authViewModel.isLoading
                                ? null
                                : _submitLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: EscomTheme.escomCyan,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                                  EscomTheme.escomCyan.withValues(alpha: 0.6),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: widget.authViewModel.isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Iniciar sesión',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Composición inferior con frase de marca y mascota UDI del marco 01 · Acceso en Figma.
                        const SizedBox(
                          height: 256,
                          child: Stack(
                            children: <Widget>[
                              Positioned(
                                left: 0,
                                top: 44,
                                child: Text(
                                  'Soporte\npara tu\ncampus.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    height: 1.35,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: -8,
                                top: 0,
                                bottom: 0,
                                width: 256,
                                child: PocketMascotImage(
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
