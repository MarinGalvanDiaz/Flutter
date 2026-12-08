import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/services/api_client_service.dart';
import '../../../../domain/models/user_model.dart';

/// MVVM ViewModel for user authentication, session control, email verification,
/// password recovery, and profile preferences (RF1).
class AuthViewModel extends ChangeNotifier {
  /// Creates an [AuthViewModel].
  AuthViewModel({required this.authRepository});

  final AuthRepository authRepository;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  String? _pendingVerificationEmail;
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

  /// Email awaiting 6-digit verification if the user tried to sign in before verifying.
  String? get pendingVerificationEmail => _pendingVerificationEmail;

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
    _pendingVerificationEmail = null;
    notifyListeners();

    try {
      final result = await authRepository.login(
        emailOrIdentifier: emailOrIdentifier,
        password: password,
      );
      _currentUser = result.user;
      return true;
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

  /// Step 1 of Registration: Submits user data and sends a 6-digit verification code by email.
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

  /// Step 2 of Registration: Verifies the 6-digit code sent by email.
  ///
  /// Returns `verified: true, pendingApproval: false` (and authenticates immediately)
  /// for `alumno`, or `verified: true, pendingApproval: true` for `trabajador_udi`.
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

  /// Resends a new 6-digit verification code to [email].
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

  /// Confirms the 6-digit recovery code and updates the password (RF1).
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
