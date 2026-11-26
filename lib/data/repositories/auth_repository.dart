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

  /// Registers a new user account with a BCrypt-hashed password.
  Future<UserModel> register({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    final result = await apiClient.register(
      identifier: identifier,
      fullName: fullName,
      email: email,
      password: password,
      role: role,
      phone: phone,
    );
    _currentUser = result.user;
    await secureStorage.saveSession(
      token: result.token,
      user: result.user,
    );
    return result.user;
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
