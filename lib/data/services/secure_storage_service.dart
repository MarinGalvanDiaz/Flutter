import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/app_env.dart';
import '../../domain/models/user_model.dart';

/// Manages encrypted storage of JWT tokens and sensitive credentials on the
/// mobile device using Keychain (iOS) and Keystore/EncryptedSharedPreferences (Android),
/// as well as BCrypt password hashing utilities.
class SecureStorageService {
  /// Creates a [SecureStorageService].
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const String _jwtKey = 'udi_escom_jwt_token_v1';
  static const String _userJsonKey = 'udi_escom_active_user_v1';

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};

  /// Hashes a plain-text [password] using the BCrypt algorithm with a random salt.
  String hashPasswordWithBcrypt(String password) {
    final salt = BCrypt.gensalt(logRounds: AppEnv.bcryptCost);
    return BCrypt.hashpw(password, salt);
  }

  /// Verifies a plain-text [password] against a BCrypt [hash].
  bool verifyPasswordWithBcrypt(String password, String hash) {
    if (password.isEmpty || hash.isEmpty) return false;
    try {
      return BCrypt.checkpw(password, hash);
    } on Object {
      return false;
    }
  }

  /// Persists the authenticated [token] and [user] profile securely.
  Future<void> saveSession({
    required String token,
    required UserModel user,
  }) async {
    final userRaw = jsonEncode(user.toJson());
    _memoryFallback[_jwtKey] = token;
    _memoryFallback[_userJsonKey] = userRaw;
    try {
      await _storage.write(key: _jwtKey, value: token);
      await _storage.write(key: _userJsonKey, value: userRaw);
    } on Object {
      // Fallback kept in _memoryFallback when running in widget test environment.
    }
  }

  /// Retrieves the stored JWT token, or `null` if no session is active.
  Future<String?> readToken() async {
    try {
      final token = await _storage.read(key: _jwtKey);
      if (token != null && token.isNotEmpty) return token;
    } on Object {
      // Ignore platform channel exception in headless test environments.
    }
    return _memoryFallback[_jwtKey];
  }

  /// Retrieves the cached authenticated [UserModel], or `null` if none exists.
  Future<UserModel?> readUser() async {
    String? raw;
    try {
      raw = await _storage.read(key: _userJsonKey);
    } on Object {
      raw = _memoryFallback[_userJsonKey];
    }
    raw ??= _memoryFallback[_userJsonKey];
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  /// Securely wipes the active session token and user profile on logout (RF1).
  Future<void> clearSession() async {
    _memoryFallback.remove(_jwtKey);
    _memoryFallback.remove(_userJsonKey);
    try {
      await _storage.delete(key: _jwtKey);
      await _storage.delete(key: _userJsonKey);
    } on Object {
      // Ignore in test environment.
    }
  }
}
