import '../../domain/models/system_alert_model.dart';
import '../../domain/models/user_model.dart';
import '../services/api_client_service.dart';
import '../services/secure_storage_service.dart';

/// Repositorio que actúa como única fuente de verdad para la autenticación,
/// actualización de contraseñas con BCrypt, gestión de sesiones JWT y perfil de usuario (RF1).
class AuthRepository {
  /// Crea una instancia de [AuthRepository] inyectando [apiClient] para comunicación
  /// remota/espejo y [secureStorage] para persistencia cifrada de credenciales.
  AuthRepository({
    required this.apiClient,
    required this.secureStorage,
  });

  final ApiClientService apiClient;
  final SecureStorageService secureStorage;

  UserModel? _currentUser;

  /// Usuario autenticado actualmente en memoria, o `null` si no hay sesión iniciada.
  UserModel? get currentUser => _currentUser;

  /// Restaura una sesión JWT existente desde el almacenamiento cifrado al iniciar la app.
  /// Devuelve el [UserModel] almacenado si existe un token válido; en caso contrario, `null`.
  Future<UserModel?> restoreSession() async {
    final token = await secureStorage.readToken();
    final user = await secureStorage.readUser();
    if (token != null && token.isNotEmpty && user != null) {
      _currentUser = user;
      return user;
    }
    return null;
  }

  /// Inicia sesión validando [emailOrIdentifier] (correo, boleta o número de empleado)
  /// y [password], guardando el token JWT y el perfil en almacenamiento seguro.
  Future<({UserModel user, SystemAlertModel alert})> login({
    required String emailOrIdentifier,
    required String password,
  }) async {
    final result = await apiClient.login(
      emailOrIdentifier: emailOrIdentifier,
      password: password,
    );
    _currentUser = result.user;
    await secureStorage.saveSession(
      token: result.token,
      user: result.user,
    );
    return (user: result.user, alert: result.alert);
  }

  /// Paso 1 del registro: envía los datos del usuario ([identifier], [fullName],
  /// [email], [password], [role] y [phone] opcional) y dispara un código de
  /// verificación de 6 dígitos por correo vía Mailtrap.
  Future<({String email, bool requiresJefeApproval, String message})>
      requestRegistration({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    return apiClient.requestRegistration(
      identifier: identifier,
      fullName: fullName,
      email: email,
      password: password,
      role: role,
      phone: phone,
    );
  }

  /// Paso 2 del registro: valida el código de verificación [code] enviado a [email].
  ///
  /// - Si la cuenta no requiere aprobación adicional (p. ej. `alumno`), guarda el
  ///   token JWT de sesión y autentica al usuario de inmediato.
  /// - Si la cuenta corresponde a `trabajador_udi`, devuelve `pendingApproval: true`
  ///   sin abrir sesión hasta que el Jefe de la UDI la apruebe.
  Future<({bool pendingApproval, UserModel user, String message})>
      verifyRegistrationEmail({
    required String email,
    required String code,
  }) async {
    final result = await apiClient.verifyRegistrationEmail(
      email: email,
      code: code,
    );
    if (!result.pendingApproval &&
        result.token != null &&
        result.token!.isNotEmpty) {
      _currentUser = result.user;
      await secureStorage.saveSession(
        token: result.token!,
        user: result.user,
      );
    }
    return (
      pendingApproval: result.pendingApproval,
      user: result.user,
      message: result.message,
    );
  }

  /// Reenvía un nuevo código de verificación de 6 dígitos a un correo [email] aún no verificado.
  Future<String> resendVerificationCode(String email) {
    return apiClient.resendVerificationCode(email);
  }

  /// Actualiza el perfil del usuario activo ([fullName], [phone], [avatarUrl]) y,
  /// opcionalmente, su contraseña cifrada con BCrypt mediante [newPassword] (RF1).
  /// Lanza [StateError] si no hay una sesión activa.
  Future<UserModel> updateProfile({
    required String fullName,
    String? phone,
    String? avatarUrl,
    String? newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('No hay una sesión activa.');
    }

    final updated = await apiClient.updateProfile(
      userId: user.id,
      fullName: fullName,
      phone: phone,
      avatarUrl: avatarUrl,
      newPassword: newPassword,
    );
    _currentUser = updated;

    final existingToken = await secureStorage.readToken() ?? '';
    await secureStorage.saveSession(token: existingToken, user: updated);
    return updated;
  }

  /// Solicita el envío de un código de recuperación de contraseña por correo vía Mailtrap a [email] (RF1).
  Future<void> requestPasswordReset(String email) async {
    await apiClient.requestPasswordReset(email);
  }

  /// Valida el código de recuperación [code] enviado a [email] y actualiza la contraseña a [newPassword] (RF1).
  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) {
    return apiClient.confirmPasswordReset(
      email: email,
      code: code,
      newPassword: newPassword,
    );
  }

  /// Cierra la sesión de forma segura limpiando el usuario en memoria y el token JWT cifrado (RF1).
  Future<void> logout() async {
    _currentUser = null;
    await secureStorage.clearSession();
  }

  /// Elimina de forma permanente la cuenta del usuario actual en el servidor y borra la sesión local.
  /// Lanza [StateError] si no existe una sesión activa.
  Future<void> deleteAccount() async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('No hay una sesión activa para eliminar.');
    }
    await apiClient.deleteOwnProfile(user.id);
    _currentUser = null;
    await secureStorage.clearSession();
  }
}
