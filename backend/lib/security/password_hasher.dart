import 'package:bcrypt/bcrypt.dart';

/// Provides secure password hashing and verification using the BCrypt algorithm.
class PasswordHasher {
  /// Creates a [PasswordHasher] with the specified [logRounds] cost factor.
  const PasswordHasher({this.logRounds = 12});

  /// The logarithmic work factor for BCrypt salt generation (between 10 and 14).
  final int logRounds;

  /// Hashes a plain-text [password] using BCrypt with a fresh cryptographic salt.
  String hashPassword(String password) {
    if (password.length < 8) {
      throw ArgumentError('La contraseña debe tener al menos 8 caracteres.');
    }
    final clampedRounds = logRounds.clamp(10, 14);
    final salt = BCrypt.gensalt(logRounds: clampedRounds);
    return BCrypt.hashpw(password, salt);
  }

  /// Verifies whether a plain-text [password] matches a stored BCrypt [hashed].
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
