import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Decoded and verified payload of an authentication JWT.
class JwtClaims {
  /// Creates a verified [JwtClaims] instance.
  const JwtClaims({
    required this.userId,
    required this.email,
    required this.role,
    required this.fullName,
    required this.identifier,
    required this.issuedAt,
    required this.expiresAt,
  });

  /// The unique user identifier (`sub`).
  final String userId;

  /// The user's institutional email.
  final String email;

  /// The user's role (`jefe_udi`, `trabajador_udi`, `servicio_social`, `alumno`).
  final String role;

  /// The user's full display name.
  final String fullName;

  /// The user's boleta or employee number.
  final String identifier;

  /// Token issue timestamp (UTC).
  final DateTime issuedAt;

  /// Token expiration timestamp (UTC).
  final DateTime expiresAt;

  /// Whether the token is expired relative to [now].
  bool isExpired({DateTime? now}) {
    final reference = (now ?? DateTime.now()).toUtc();
    return reference.isAfter(expiresAt);
  }
}

/// Signs and verifies stateless JSON Web Tokens (JWT) using HMAC-SHA256.
class JwtService {
  /// Creates a [JwtService] with the secret key from [EnvConfig].
  JwtService({
    required String secret,
    this.expirationHours = 24,
  }) : _secretBytes = utf8.encode(secret);

  final List<int> _secretBytes;

  /// Default validity duration in hours for issued tokens.
  final int expirationHours;

  /// Issues a signed JWT for the authenticated user.
  String generateToken({
    required String userId,
    required String email,
    required String role,
    required String fullName,
    required String identifier,
    DateTime? issuedAt,
  }) {
    final now = (issuedAt ?? DateTime.now()).toUtc();
    final exp = now.add(Duration(hours: expirationHours));

    final header = <String, Object>{
      'alg': 'HS256',
      'typ': 'JWT',
    };

    final payload = <String, Object>{
      'sub': userId,
      'email': email,
      'role': role,
      'name': fullName,
      'identifier': identifier,
      'iss': 'udi-escom-ipn',
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': exp.millisecondsSinceEpoch ~/ 1000,
    };

    final encodedHeader = _base64UrlEncodeNoPad(utf8.encode(jsonEncode(header)));
    final encodedPayload =
        _base64UrlEncodeNoPad(utf8.encode(jsonEncode(payload)));
    final signingInput = '$encodedHeader.$encodedPayload';
    final signature = _sign(signingInput);

    return '$signingInput.$signature';
  }

  /// Verifies [token] and returns its [JwtClaims], or `null` if invalid/expired.
  JwtClaims? verifyToken(String token, {DateTime? now}) {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }

    final signingInput = '${parts[0]}.${parts[1]}';
    final expectedSignature = _sign(signingInput);

    if (!_constantTimeEquals(parts[2], expectedSignature)) {
      return null;
    }

    try {
      final payloadJson = utf8.decode(_base64UrlDecodePadded(parts[1]));
      final payload = jsonDecode(payloadJson) as Map<String, dynamic>;

      final iatSeconds = payload['iat'] as int?;
      final expSeconds = payload['exp'] as int?;
      final sub = payload['sub'] as String?;
      final email = payload['email'] as String?;
      final role = payload['role'] as String?;
      final name = payload['name'] as String? ?? '';
      final identifier = payload['identifier'] as String? ?? '';

      if (iatSeconds == null ||
          expSeconds == null ||
          sub == null ||
          email == null ||
          role == null) {
        return null;
      }

      final claims = JwtClaims(
        userId: sub,
        email: email,
        role: role,
        fullName: name,
        identifier: identifier,
        issuedAt:
            DateTime.fromMillisecondsSinceEpoch(iatSeconds * 1000, isUtc: true),
        expiresAt:
            DateTime.fromMillisecondsSinceEpoch(expSeconds * 1000, isUtc: true),
      );

      if (claims.isExpired(now: now)) {
        return null;
      }

      return claims;
    } on Object {
      return null;
    }
  }

  String _sign(String signingInput) {
    final hmac = Hmac(sha256, _secretBytes);
    final digest = hmac.convert(utf8.encode(signingInput));
    return _base64UrlEncodeNoPad(digest.bytes);
  }

  static String _base64UrlEncodeNoPad(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  static List<int> _base64UrlDecodePadded(String input) {
    var normalized = input;
    while (normalized.length % 4 != 0) {
      normalized += '=';
    }
    return base64Url.decode(normalized);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
