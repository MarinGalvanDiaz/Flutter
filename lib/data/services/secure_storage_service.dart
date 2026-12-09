import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/app_env.dart';
import '../../domain/models/user_model.dart';

/// Administra el almacenamiento cifrado de tokens JWT y credenciales sensibles en el
/// dispositivo móvil usando Keychain (iOS) y Keystore/EncryptedSharedPreferences (Android),
/// además de utilidades para cifrado y verificación de contraseñas con BCrypt.
class SecureStorageService {
  /// Crea una instancia de [SecureStorageService], permitiendo inyectar un
  /// [FlutterSecureStorage] personalizado para pruebas.
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const String _jwtKey = 'udi_escom_jwt_token_v1';
  static const String _userJsonKey = 'udi_escom_active_user_v1';

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};

  /// Genera el hash de una contraseña en texto plano [password] usando BCrypt con sal aleatoria.
  String hashPasswordWithBcrypt(String password) {
    final salt = BCrypt.gensalt(logRounds: AppEnv.bcryptCost);
    return BCrypt.hashpw(password, salt);
  }

  /// Verifica si una contraseña en texto plano [password] coincide con el hash BCrypt [hash].
  bool verifyPasswordWithBcrypt(String password, String hash) {
    if (password.isEmpty || hash.isEmpty) return false;
    try {
      return BCrypt.checkpw(password, hash);
    } on Object {
      return false;
    }
  }

  /// Almacena de forma segura el [token] JWT autenticado y el perfil del usuario [user].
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
      // Respaldo conservado en _memoryFallback al ejecutar en entorno de pruebas de widgets.
    }
  }

  /// Recupera el token JWT almacenado, o `null` si no hay ninguna sesión activa.
  Future<String?> readToken() async {
    try {
      final token = await _storage.read(key: _jwtKey);
      if (token != null && token.isNotEmpty) return token;
    } on Object {
      // Ignorar excepción de canal de plataforma en entornos de pruebas headless.
    }
    return _memoryFallback[_jwtKey];
  }

  /// Recupera el [UserModel] autenticado en caché, o `null` si no existe ninguno.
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

  /// Borra de forma segura el token de sesión activo y el perfil de usuario al cerrar sesión (RF1).
  Future<void> clearSession() async {
    _memoryFallback.remove(_jwtKey);
    _memoryFallback.remove(_userJsonKey);
    try {
      await _storage.delete(key: _jwtKey);
      await _storage.delete(key: _userJsonKey);
    } on Object {
      // Ignorar en entornos de prueba sin almacenamiento nativo.
    }
  }
}
