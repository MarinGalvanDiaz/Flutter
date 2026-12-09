import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/services/api_client_service.dart';
import '../../../../domain/models/user_model.dart';

/// ViewModel MVVM para autenticación de usuarios, control de sesión, verificación
/// de correo, recuperación de contraseña y preferencias de perfil (RF1).
class AuthViewModel extends ChangeNotifier {
  /// Crea una instancia de [AuthViewModel].
  AuthViewModel({required this.authRepository});

  final AuthRepository authRepository;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  String? _pendingVerificationEmail;
  ThemeMode _themeMode = ThemeMode.light;

  /// Usuario actualmente autenticado en la sesión activa.
  UserModel? get currentUser => _currentUser;

  /// Indica si existe una sesión de usuario activa.
  bool get isAuthenticated => _currentUser != null;

  /// Indica si hay una solicitud de autenticación en curso.
  bool get isLoading => _isLoading;

  /// Último mensaje de error dirigido al usuario, si existe.
  String? get errorMessage => _errorMessage;

  /// Último mensaje informativo de confirmación, si existe.
  String? get infoMessage => _infoMessage;

  /// Correo pendiente de verificación de 6 dígitos si el usuario intentó iniciar sesión sin verificarlo.
  String? get pendingVerificationEmail => _pendingVerificationEmail;

  /// Preferencia de tema visual activa (modo claro u oscuro en preferencias de perfil RF1).
  ThemeMode get themeMode => _themeMode;

  /// Restaura al iniciar la aplicación cualquier sesión JWT cifrada guardada en [AuthRepository].
  Future<void> initializeSession() async {
    _isLoading = true;
    notifyListeners();
    try {
      _currentUser = await authRepository.restoreSession();
    } on Object {
      _currentUser = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Autentica al usuario mediante correo institucional o identificador (boleta/empleado) y contraseña.
  Future<bool> login({
    required String emailOrIdentifier,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _pendingVerificationEmail = null;
    notifyListeners();

    try {
      final result = await authRepository.login(
        emailOrIdentifier: emailOrIdentifier,
        password: password,
      );
      _currentUser = result.user;
      return true;
    // Si la cuenta aún no verifica su correo, conserva el correo para redirigir al flujo de código.
    } on EmailVerificationRequiredException catch (e) {
      _pendingVerificationEmail = e.email;
      _errorMessage = e.message;
      return false;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Paso 1 del registro: envía los datos del usuario y manda un código de verificación de 6 dígitos por correo.
  Future<({bool sent, bool requiresJefeApproval, String? email})>
      requestRegistration({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await authRepository.requestRegistration(
        identifier: identifier,
        fullName: fullName,
        email: email,
        password: password,
        role: role,
        phone: phone,
      );
      _pendingVerificationEmail = result.email;
      _infoMessage = result.message;
      return (
        sent: true,
        requiresJefeApproval: result.requiresJefeApproval,
        email: result.email,
      );
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return (sent: false, requiresJefeApproval: false, email: null);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Paso 2 del registro: valida el código de 6 dígitos enviado al correo electrónico.
  ///
  /// Devuelve `verified: true, pendingApproval: false` (y autentica de inmediato)
  /// para `alumno`, o `verified: true, pendingApproval: true` para `trabajador_udi`.
  Future<({bool verified, bool pendingApproval, String? message})>
      verifyEmailCode({
    required String email,
    required String code,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await authRepository.verifyRegistrationEmail(
        email: email,
        code: code,
      );
      _pendingVerificationEmail = null;
      if (!result.pendingApproval) {
        _currentUser = result.user;
      } else {
        _infoMessage = result.message;
      }
      return (
        verified: true,
        pendingApproval: result.pendingApproval,
        message: result.message,
      );
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return (verified: false, pendingApproval: false, message: null);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Reenvía un nuevo código de verificación de 6 dígitos a [email].
  Future<bool> resendVerificationCode(String email) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final msg = await authRepository.resendVerificationCode(email);
      _infoMessage = msg;
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Actualiza el perfil del usuario activo y, opcionalmente, su contraseña con hash BCrypt (RF1).
  Future<bool> updateProfile({
    required String fullName,
    String? phone,
    String? avatarUrl,
    String? newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final updated = await authRepository.updateProfile(
        fullName: fullName,
        phone: phone,
        avatarUrl: avatarUrl,
        newPassword: newPassword,
      );
      _currentUser = updated;
      _infoMessage = 'Perfil actualizado correctamente.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Envía un correo de recuperación de contraseña mediante Mailtrap (RF1).
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await authRepository.requestPasswordReset(email);
      _infoMessage =
          'Se envió el código de recuperación a $email.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Confirma el código de recuperación de 6 dígitos y actualiza la contraseña (RF1).
  Future<bool> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final msg = await authRepository.confirmPasswordReset(
        email: email,
        code: code,
        newPassword: newPassword,
      );
      _infoMessage = msg;
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Alterna entre los modos de tema claro y oscuro (preferencias de cuenta RF1).
  void toggleThemeMode() {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// Limpia los banners de mensajes informativos o de error activos.
  void clearMessages() {
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  /// Elimina de forma permanente la cuenta del usuario actual y cierra la sesión.
  Future<bool> deleteAccount() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await authRepository.deleteAccount();
      _currentUser = null;
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Cierra la sesión de forma segura y borra el token JWT almacenado (RF1).
  Future<void> logout() async {
    await authRepository.logout();
    _currentUser = null;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }
}
