/// Defines the 4 user roles in the UDI ESCOM incidence management system.
enum UserRole {
  /// Jefe de la Unidad de Informática: sees all tickets, assigns manually or
  /// automatically via button, and controls the global internet outage switch.
  jefeUdi('jefe_udi', 'Jefe de la UDI'),

  /// Trabajador de la UDI: sees assigned tickets, delegates to social service
  /// students, and can close tickets with finished-work photo evidence.
  trabajadorUdi('trabajador_udi', 'Trabajador UDI'),

  /// Alumno de Servicio Social: sees assigned tickets and closes them by
  /// attaching a mandatory photo of the finished work.
  servicioSocial('servicio_social', 'Servicio Social UDI'),

  /// Alumno de la ESCOM: creates reports (equipment malfunction or institutional
  /// email loss), sees global internet outage alerts, and works offline/online.
  alumno('alumno', 'Alumno ESCOM');

  const UserRole(this.apiValue, this.displayName);

  /// The canonical identifier used in PostgreSQL and the REST API.
  final String apiValue;

  /// Human-readable label for the UI.
  final String displayName;

  /// Whether this role is authorized to close reports (Trabajadores, Servicio Social, Jefe).
  bool get canCloseTickets =>
      this == UserRole.jefeUdi ||
      this == UserRole.trabajadorUdi ||
      this == UserRole.servicioSocial;

  /// Whether this role can assign tickets to social service students.
  bool get canAssignSocialService =>
      this == UserRole.jefeUdi || this == UserRole.trabajadorUdi;

  /// Parses a [UserRole] from its [raw] string representation.
  static UserRole fromApi(String raw) {
    for (final role in UserRole.values) {
      if (role.apiValue == raw) return role;
    }
    return UserRole.alumno;
  }
}

/// Immutable domain model representing an authenticated or listed user.
class UserModel {
  /// Creates a [UserModel].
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

  /// Unique identifier (`usr_...`).
  final String id;

  /// Boleta (students) or Employee ID (UDI staff).
  final String identifier;

  /// Full name of the user.
  final String fullName;

  /// Institutional email (`@escom.ipn.mx` or `@alumno.ipn.mx`).
  final String email;

  /// Role in the UDI ESCOM hierarchy.
  final UserRole role;

  /// Contact phone or extension.
  final String? phone;

  /// Optional avatar URL or base64 image.
  final String? avatarUrl;

  /// Whether the user has verified their email address with a 6-digit code.
  final bool emailVerified;

  /// Whether the user's account is approved (required for `trabajador_udi`).
  final bool isApproved;

  /// Number of currently active (non-closed) assigned tickets.
  final int activeAssignedTickets;

  /// Deserializes a [UserModel] from a JSON map.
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

  /// Serializes this [UserModel] to a JSON map.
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

  /// Returns a new [UserModel] with updated fields.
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
