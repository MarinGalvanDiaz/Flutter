import 'package:bcrypt/bcrypt.dart';

/// Proporciona cifrado (hashing) y verificación segura de contraseñas mediante BCrypt.
class PasswordHasher {
  /// Crea un [PasswordHasher] con el factor de costo [logRounds] indicado.
  const PasswordHasher({this.logRounds = 12});

  /// Factor de trabajo logarítmico para generar la sal de BCrypt (acotado entre 10 y 14).
  final int logRounds;

  /// Genera el hash BCrypt de una contraseña en texto plano [password] usando una sal aleatoria única.
  ///
  /// Lanza un [ArgumentError] si la contraseña tiene menos de 8 caracteres.
  String hashPassword(String password) {
    if (password.length < 8) {
      throw ArgumentError('La contraseña debe tener al menos 8 caracteres.');
    }
    final clampedRounds = logRounds.clamp(10, 14);
    final salt = BCrypt.gensalt(logRounds: clampedRounds);
    return BCrypt.hashpw(password, salt);
  }

  /// Verifica si la contraseña en texto plano [password] coincide con el hash BCrypt [hashed].
  bool verifyPassword(String password, String hashed) {
    if (password.isEmpty || hashed.isEmpty) {
      return false;
    }
    try {
      return BCrypt.checkpw(password, hashed);
    } on Object {
      return false;
    }
  }
}
