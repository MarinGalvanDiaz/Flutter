import 'package:material_ui/material_ui.dart';

import '../../../core/theme/escom_theme.dart';
import '../../../core/widgets/pocket_udi_widgets.dart';
import '../view_models/auth_view_model.dart';

/// Password recovery screen styled after Pocket UDI Figma forms (RF1).
class ForgotPasswordView extends StatefulWidget {
  /// Creates a [ForgotPasswordView].
  const ForgotPasswordView({
    super.key,
    required this.authViewModel,
  });

  final AuthViewModel authViewModel;

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final TextEditingController _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Código enviado a $email. Revisa tu bandeja.',
          ),
        ),
      );
      Navigator.of(context).pop();
    }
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PocketScreenHeader(
                    title: 'Recuperar acceso',
                    subtitle:
                        'Te enviaremos un código temporal a tu correo institucional.',
                    onBack: () => Navigator.of(context).pop(),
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
                  const SizedBox(height: 20),
                  const Text(
                    'Correo institucional',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: EscomTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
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
                          'Usa tu cuenta @alumno.ipn.mx o @escom.ipn.mx para recibir las instrucciones.',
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
                    onPressed: _sendReset,
                    child: const Text('Enviar código de recuperación'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
