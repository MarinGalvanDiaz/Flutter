/// Define los 4 roles de usuario en el sistema de gestión de incidencias UDI ESCOM.
enum UserRole {
  /// Jefe de la Unidad de Informática: visualiza todos los tickets, asigna de forma
  /// manual o automática, aprueba trabajadores, gestiona roles y controla el aviso global de red.
  jefeUdi('jefe_udi', 'Jefe de la UDI'),

  /// Trabajador de la UDI: atiende tickets asignados, puede delegarlos a alumnos de
  /// servicio social y cerrar reportes adjuntando evidencia fotográfica del trabajo terminado.
  trabajadorUdi('trabajador_udi', 'Trabajador UDI'),

  /// Alumno de Servicio Social: visualiza los tickets asignados, puede solicitar ayuda
  /// técnica y cerrar reportes adjuntando obligatoriamente una foto del trabajo realizado.
  servicioSocial('servicio_social', 'Servicio Social UDI'),

  /// Alumno de la ESCOM: levanta reportes (mal funcionamiento de equipo o pérdida de
  /// correo institucional), consulta alertas globales de internet y opera en modo online/offline.
  alumno('alumno', 'Alumno ESCOM');

  const UserRole(this.apiValue, this.displayName);

  /// Identificador canónico utilizado en PostgreSQL y en la API REST.
  final String apiValue;

  /// Etiqueta legible para mostrar en la interfaz de usuario.
  final String displayName;

  /// Indica si este rol está autorizado para cerrar reportes (Jefe, Trabajadores y Servicio Social).
  bool get canCloseTickets =>
      this == UserRole.jefeUdi ||
      this == UserRole.trabajadorUdi ||
      this == UserRole.servicioSocial;

  /// Indica si este rol puede asignar tickets a alumnos de servicio social.
  bool get canAssignSocialService =>
      this == UserRole.jefeUdi || this == UserRole.trabajadorUdi;

  /// Convierte la representación en cadena [raw] proveniente de la API al valor [UserRole] correspondiente.
  /// Si no coincide con ningún rol conocido, devuelve [UserRole.alumno] por defecto.
  static UserRole fromApi(String raw) {
    for (final role in UserRole.values) {
      if (role.apiValue == raw) return role;
    }
    return UserRole.alumno;
  }
}

/// Modelo de dominio inmutable que representa a un usuario autenticado o listado en el sistema.
class UserModel {
  /// Crea una instancia de [UserModel] con los datos de identidad, rol, estado de
  /// verificación/aprobación y carga actual de tickets asignados.
  const UserModel({
    required this.id,
    required this.identifier,
    required this.fullName,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.emailVerified = true,
    this.isApproved = true,
    this.activeAssignedTickets = 0,
  });

  /// Identificador único del usuario (`usr_...`).
  final String id;

  /// Número de boleta (alumnos) o número de empleado (personal de la UDI).
  final String identifier;

  /// Nombre completo del usuario.
  final String fullName;

  /// Correo electrónico institucional (`@escom.ipn.mx` o `@alumno.ipn.mx`).
  final String email;

  /// Rol del usuario dentro de la jerarquía de la UDI ESCOM.
  final UserRole role;

  /// Teléfono de contacto o extensión interna opcional.
  final String? phone;

  /// URL o imagen en Base64 opcional del avatar del usuario.
  final String? avatarUrl;

  /// Indica si el usuario ya validó su correo electrónico mediante el código de 6 dígitos.
  final bool emailVerified;

  /// Indica si la cuenta está aprobada (requerido por el Jefe de la UDI para `trabajador_udi`).
  final bool isApproved;

  /// Cantidad de tickets activos (no cerrados) asignados actualmente al usuario.
  final int activeAssignedTickets;

  /// Deserializa un [UserModel] a partir de un mapa [json].
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String? ?? '',
      identifier: json['identifier'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: UserRole.fromApi(json['role'] as String? ?? 'alumno'),
      phone: json['phone'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      emailVerified: json['emailVerified'] as bool? ?? true,
      isApproved: json['isApproved'] as bool? ?? true,
      activeAssignedTickets:
          (json['activeAssignedTickets'] as num?)?.toInt() ?? 0,
    );
  }

  /// Serializa esta instancia de [UserModel] a un mapa JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'identifier': identifier,
        'fullName': fullName,
        'email': email,
        'role': role.apiValue,
        'phone': phone,
        'avatarUrl': avatarUrl,
        'emailVerified': emailVerified,
        'isApproved': isApproved,
        'activeAssignedTickets': activeAssignedTickets,
      };

  /// Devuelve un nuevo [UserModel] con los campos proporcionados actualizados, conservando [id].
  UserModel copyWith({
    String? identifier,
    String? fullName,
    String? email,
    UserRole? role,
    String? phone,
    String? avatarUrl,
    bool? emailVerified,
    bool? isApproved,
    int? activeAssignedTickets,
  }) {
    return UserModel(
      id: id,
      identifier: identifier ?? this.identifier,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      emailVerified: emailVerified ?? this.emailVerified,
      isApproved: isApproved ?? this.isApproved,
      activeAssignedTickets:
          activeAssignedTickets ?? this.activeAssignedTickets,
    );
  }
}
