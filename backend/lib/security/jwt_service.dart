import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Carga útil decodificada y verificada de un token JWT de autenticación.
class JwtClaims {
  /// Crea una instancia verificada de [JwtClaims].
  const JwtClaims({
    required this.userId,
    required this.email,
    required this.role,
    required this.fullName,
    required this.identifier,
    required this.issuedAt,
    required this.expiresAt,
  });

  /// Identificador único del usuario (`sub`).
  final String userId;

  /// Correo electrónico institucional del usuario.
  final String email;

  /// Rol del usuario (`jefe_udi`, `trabajador_udi`, `servicio_social`, `alumno`).
  final String role;

  /// Nombre completo del usuario para mostrar en interfaz y notificaciones.
  final String fullName;

  /// Boleta o número de empleado del usuario.
  final String identifier;

  /// Marca de tiempo de emisión del token (UTC).
  final DateTime issuedAt;

  /// Marca de tiempo de expiración del token (UTC).
  final DateTime expiresAt;

  /// Indica si el token ha expirado respecto a [now] (por defecto, la hora actual).
  bool isExpired({DateTime? now}) {
    final reference = (now ?? DateTime.now()).toUtc();
    return reference.isAfter(expiresAt);
  }
}

/// Firma y verifica tokens JWT sin estado (stateless) mediante HMAC-SHA256.
class JwtService {
  /// Crea un [JwtService] usando la clave secreta configurada en [EnvConfig].
  JwtService({
    required String secret,
    this.expirationHours = 24,
  }) : _secretBytes = utf8.encode(secret);

  final List<int> _secretBytes;

  /// Duración predeterminada de vigencia en horas para los tokens emitidos.
  final int expirationHours;

  /// Emite un JWT firmado con HS256 para el usuario autenticado.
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

  /// Verifica la firma y vigencia de [token] y devuelve sus [JwtClaims],
  /// o `null` si está malformado, alterado o expirado.
  JwtClaims? verifyToken(String token, {DateTime? now}) {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }

    final signingInput = '${parts[0]}.${parts[1]}';
    final expectedSignature = _sign(signingInput);

    // Compara la firma en tiempo constante para mitigar ataques de temporización.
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

  /// Calcula la firma HMAC-SHA256 codificada en Base64URL sin relleno.
  String _sign(String signingInput) {
    final hmac = Hmac(sha256, _secretBytes);
    final digest = hmac.convert(utf8.encode(signingInput));
    return _base64UrlEncodeNoPad(digest.bytes);
  }

  /// Codifica bytes en Base64URL omitiendo el carácter `=` requerido por el estándar JWT.
  static String _base64UrlEncodeNoPad(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Restaura el relleno `=` antes de decodificar una cadena Base64URL.
  static List<int> _base64UrlDecodePadded(String input) {
    var normalized = input;
    while (normalized.length % 4 != 0) {
      normalized += '=';
    }
    return base64Url.decode(normalized);
  }

  /// Compara dos cadenas carácter por carácter en tiempo constante.
  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
