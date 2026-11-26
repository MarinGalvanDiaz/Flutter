import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../domain/models/user_model.dart';

/// MVVM ViewModel for user authentication, session control, password recovery,
/// and profile preferences (RF1).
class AuthViewModel extends ChangeNotifier {
  /// Creates an [AuthViewModel].
  AuthViewModel({required this.authRepository});

  final AuthRepository authRepository;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  ThemeMode _themeMode = ThemeMode.light;

  /// Currently authenticated user.
  UserModel? get currentUser => _currentUser;

  /// Whether a session is currently active.
  bool get isAuthenticated => _currentUser != null;

  /// Whether an authentication request is in flight.
  bool get isLoading => _isLoading;

  /// Latest user-facing error message, if any.
  String? get errorMessage => _errorMessage;

  /// Latest informational confirmation message, if any.
  String? get infoMessage => _infoMessage;

  /// Active theme preference (Light / Dark mode in RF1 Profile Preferences).
  ThemeMode get themeMode => _themeMode;

  /// Restores any encrypted JWT session from [AuthRepository] on launch.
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

  /// Authenticates with email/boleta and password.
  Future<bool> login({
    required String emailOrIdentifier,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await authRepository.login(
        emailOrIdentifier: emailOrIdentifier,
        password: password,
      );
      _currentUser = result.user;
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Registers a new user account with a BCrypt-hashed password.
  Future<bool> register({
    required String identifier,
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await authRepository.register(
        identifier: identifier,
        fullName: fullName,
        email: email,
        password: password,
        role: role,
        phone: phone,
      );
      _currentUser = user;
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the active user's profile and optional BCrypt password (RF1).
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

  /// Sends a password recovery email via Mailtrap (RF1).
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await authRepository.requestPasswordReset(email);
      _infoMessage =
          'Se envió el código de recuperación a $email mediante Mailtrap.';
      return true;
    } on Object catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Toggles between Light and Dark theme modes (RF1 Account Preferences).
  void toggleThemeMode() {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// Clears any active feedback banners.
  void clearMessages() {
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  /// Permanently deletes the current user's account/profile and logs out.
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

  /// Logs out securely and wipes the stored JWT token (RF1).
  Future<void> logout() async {
    await authRepository.logout();
    _currentUser = null;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }
}
