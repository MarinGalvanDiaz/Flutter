import '../../domain/models/system_alert_model.dart';
import '../../domain/models/user_model.dart';
import '../services/api_client_service.dart';
import '../services/secure_storage_service.dart';

/// Repository acting as the single source of truth for authentication,
/// BCrypt password updates, JWT session management, and user profile (RF1).
class AuthRepository {
  /// Creates an [AuthRepository].
  AuthRepository({
    required this.apiClient,
    required this.secureStorage,
  });

  final ApiClientService apiClient;
  final SecureStorageService secureStorage;

  UserModel? _currentUser;

  /// The currently authenticated user, if any.
  UserModel? get currentUser => _currentUser;

  /// Restores an existing JWT session from encrypted storage on app startup.
  Future<UserModel?> restoreSession() async {
    final token = await secureStorage.readToken();
    final user = await secureStorage.readUser();
    if (token != null && token.isNotEmpty && user != null) {
      _currentUser = user;
      return user;
    }
    return null;
  }

  /// Signs in with email or boleta/employee ID and password.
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

  /// Step 1 of Registration: Submits user registration and triggers a 6-digit
  /// email verification code via Mailtrap.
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

  /// Step 2 of Registration: Validates the 6-digit email verification code.
  ///
  /// - If the account requires no further approval (e.g. `alumno`), saves the
  ///   session JWT and authenticates immediately.
  /// - If the account is a `trabajador_udi`, returns `pendingApproval: true`
  ///   without opening a session until the Jefe de la UDI approves it.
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

  /// Resends a 6-digit verification code to an unverified email address.
  Future<String> resendVerificationCode(String email) {
    return apiClient.resendVerificationCode(email);
  }

  /// Updates the active user's profile and optional BCrypt password (RF1).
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

  /// Sends a password recovery code via Mailtrap (RF1).
  Future<void> requestPasswordReset(String email) async {
    await apiClient.requestPasswordReset(email);
  }

  /// Validates the 6-digit recovery code and updates the user's password (RF1).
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

  /// Securely logs out and clears the encrypted JWT token (RF1).
  Future<void> logout() async {
    _currentUser = null;
    await secureStorage.clearSession();
  }

  /// Permanently deletes the current user's profile and wipes the local session.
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
